unit SnippetRunner;

interface

uses
    Core.Entities.Snippet,
    Core.Entities.RunAudit,
    Core.Interfaces.App,
    Core.Interfaces.Automation,
    Core.Interfaces.Services,
    Core.Interfaces.UI,
    MacroInputTypes,
    System.SysUtils,
    Winapi.Windows,
    WindowMonitor
    ;

type
    TSnippetRunner = class
    private
        FUserID: Integer;
        FAppContext: IAppContext;
    public
        // Контекст цепочки для аудита (0 = вне цепочки); задают перед
        // ExecuteSnippetInWindow: строки аудита шага получают chain_id/chain_step
        ChainAuditID: Integer;
        ChainAuditStep: Integer;
        // Накопленные переменные цепочки (Chains 2.0): {CVAR:ИМЯ} читает
        // отсюда; для одиночного сниппета и «выполнить по порядку» пуст
        ChainVariables: TArray<string>;
        // Глобальный флаг «идёт интерактивная прелюдия макроса» (диалоги,
        // валидация, выбор окна). class var - чтобы сигнал был виден всем
        // читателям: WM_ACTIVATEAPP в MainForm, цепочкам, диагностике
        // локализации и быстрому поиску. Контракт: доступ только из главного
        // потока - все точки входа (клики UI, хоткеи через AllocateHWnd,
        // цепочки) уже там, поэтому без Interlocked; нарушение ловит
        // CheckUIThread в DEBUG. Саму фазу печати флаг не покрывает: её
        // гвардят WindowHelper.IsTypingBusy (см. IsTypingBlocked) и
        // TChainRunner.IsChainRunning
        class var IsExecuting: Boolean;
        // Коллбэк «запуск записан»: вызывается в главном потоке
        // (TMacroThread зовёт OnRecordRun через Synchronize)
        OnRunRecorded: TProc<Integer>;
        constructor Create(UserID: Integer; AppContext: IAppContext);
        function PickTargetWindow(out TargetHWND: HWND): Boolean;
        procedure ExecuteSnippet(const Snippet: TSnippetDTO);
        function ExecuteSnippetInWindow(const Snippet: TSnippetDTO; TargetHWND: HWND): Boolean;
        // Предпросмотр без выбора окна и без печати
        procedure DryRunSnippet(const Snippet: TSnippetDTO);
    private
        function SelectTargetWindow(out TargetWindow: TWindowMonitorInfo): Boolean;
        function BuildMacroContext(SnippetID: Integer; TargetHWND: HWND; RunID: Int64): TMacroContext;
        function ValidateBeforeType(const Snippet: TSnippetDTO;
            AAskGuard: Boolean): Boolean;
        function TypeIntoWindow(const Snippet: TSnippetDTO; TargetHWND: HWND): Boolean;
        function DoExecuteInWindow(const Snippet: TSnippetDTO; TargetHWND: HWND): Boolean;
        function IsTypingBlocked: Boolean;
        // DEBUG-страж контракта IsExecuting; в RELEASE вырождается в NOP
        class procedure CheckUIThread; static;
    end;

implementation

uses
    ChainRunnerController,
    ChooseTerminalWindowUI,
    Common.Localization,
    DryRunFormUI,
    HostRepository,
    RunAuditService,
    InputFormUI,
    MacroStopPanelUI,
    ParamsFormUI,
    System.Classes,
    TypingGuard,
    Vcl.Controls,
    Vcl.Forms
    ;

const
    MIN_TYPING_STOP_PANEL_MS = 1500;

{ TSnippetRunner }

constructor TSnippetRunner.Create(UserID: Integer; AppContext: IAppContext);
begin
    inherited Create;
    FUserID := UserID;
    FAppContext := AppContext;
    ChainAuditID := 0;
    ChainAuditStep := 0;
    ChainVariables := nil;
end;

class procedure TSnippetRunner.CheckUIThread;
begin
    {$IFDEF DEBUG}
    Assert(TThread.CurrentThread.ThreadID = MainThreadID,
        'TSnippetRunner: IsExecuting доступен только из главного потока');
    {$ENDIF}
end;

function TSnippetRunner.SelectTargetWindow(out TargetWindow: TWindowMonitorInfo): Boolean;
begin
    Result := False;
    if not GWinMonitor.CanAutoType then
    begin
        MessageBeep(MB_ICONHAND);
        FAppContext.MessagesHandler.ShowInfo(
            TUIStateLoader.GetMessage('Terminal.HistoryEmpty')
        );
        Exit;
    end;

    if GWinMonitor.AllowedWindowCount = 1 then
    begin
        TargetWindow := GWinMonitor.GetLastAllowedWindow;
        Result := True;
    end
    else
    begin
        with TChooseTerminalWindow.Create(nil) do
        try
            Initialize(FAppContext);
            if ShowModal = mrOk then
            begin
                TargetWindow := SelectedWindow;
                Result := True;
            end;
        finally
            Free;
        end;
    end;
end;

function TSnippetRunner.BuildMacroContext(SnippetID: Integer; TargetHWND: HWND;
    RunID: Int64): TMacroContext;
var
    Context: TMacroContext;
    AppContext: IAppContext;
    SnippetService: ISnippetService;
    RunRecorded: TProc<Integer>;
    Audit: IRunAuditService;
    StartTick: DWORD;
begin
    Context := TMacroContext.Create;
    // Коллбэки ниже живут дольше этого объекта: TMacroThread выполняет макрос
    // асинхронно, а TSnippetRunner освобождается сразу после ExecuteSnippet.
    // Захватывать Self (FAppContext) в замыкания нельзя - после Free это
    // висячий указатель. Фиксируем интерфейсы в локальных переменных:
    // подсчёт ссылок удержит их, пока живы замыкания.
    AppContext := FAppContext;
    SnippetService := FAppContext.SnippetService;
    RunRecorded := OnRunRecorded;
    StartTick := GetTickCount;
    Audit := FAppContext.RunAuditService;
    Context.Executor := FAppContext.WindowHelper;
    Context.UserCanceled := False;
    Context.SnippetID := SnippetID;
    Context.UserID := FUserID;
    Context.Variables := ChainVariables;
    Context.LocalOptions.TimeoutMs := AppContext.SettingsManager.Data.Local.TimeoutMs;
    Context.LocalOptions.MaxOutputBytes := AppContext.SettingsManager.Data.Local.MaxOutputBytes;
    Context.LocalOptions.Mode := AppContext.SettingsManager.Data.Local.Mode;
    if RunID > 0 then
        // Запись уже создана BeginRun: статистику ведёт триггер trg_runs_ai,
        // легаси-вставка дублировала бы строку и удваивала exec_count.
        // OnRecordRun остаётся только для обновления строки списка
        Context.OnRecordRun :=
            procedure(SnippetID, AUserID: Integer)
            begin
                if Assigned(RunRecorded) then
                    RunRecorded(SnippetID);
            end
    else
        // Фолбэк без аудита (нет сервиса/БД старше V016): сохраняем
        // прежнее поведение легаси-вставки
        Context.OnRecordRun :=
            procedure(SnippetID, AUserID: Integer)
            begin
                SnippetService.RecordRun(SnippetID, AUserID);
                if Assigned(RunRecorded) then
                    RunRecorded(SnippetID);
            end;
    Context.OnRunOutcome :=
        procedure(AStatus: TRunStatus; AExitCodeSet: Boolean; AExitCode: Integer)
        var
            Finish: TRunAuditFinish;
        begin
            Finish := Default(TRunAuditFinish);
            Finish.Status := AStatus;
            Finish.DurationMs := GetTickCount - StartTick;
            if AExitCodeSet then
            begin
                Finish.LocalExitCodeSet := True;
                Finish.LocalExitCode := AExitCode;
            end;
            Audit.FinishRun(RunID, Finish);
        end;

    // Коллбэк для ввода
    Context.OnInput :=
        function(const Prompt: string): string
        begin
            Result := ''; // Здесь Result - это возвращаемая строка для OnInput

            // Обращаемся к переменной Context из внешней области видимости
            if ShowInputForm(Prompt, Context.CurrentDefaultValue, Context.CurrentInputType, AppContext, Result) then
                Context.UserCanceled := False
            else
            begin
                Context.UserCanceled := True;
                Exit('');
            end;
        end;

    // Единый диалог для всех INPUT-параметров сниппета
    Context.OnBatchInput :=
        function(const Params: TArray<TMacroParamDescriptor>; out Values: TArray<string>): Boolean
        begin
            Result := ShowParamsForm(Params, AppContext, Values);
        end;

    // Коллбэк для подтверждения. MessageBox показывается в главном потоке:
    // из рабочего он качает чужую очередь сообщений и может остаться невидимым
    // за topmost-панелью цепочки, а главный поток в цикле ожидания цепочки
    // обслуживает Synchronize через ProcessMessages (как OnFocusLost ниже)
    Context.OnConfirm :=
        function(const Prompt: string): Boolean
        var
            Confirmed: Boolean;
        begin
            Confirmed := False;
            TThread.Synchronize(nil,
                procedure
                begin
                    Confirmed := MessageBox(0, PChar(Prompt), PChar(TUIStateLoader.GetMessage('Common.Confirmation')), MB_YESNO or MB_ICONQUESTION or MB_TOPMOST or MB_DEFBUTTON2) = IDYES;
                end);
            Result := Confirmed;
            if not Result then
                Context.UserCanceled := True;
        end;

    Context.OnLocalError :=
        procedure(Detail: string)
        begin
            TThread.Synchronize(nil,
                procedure
                begin
                    if not Application.Terminated then
                        MessageBox(0, PChar(TUIStateLoader.GetMessage('Macro.LocalError', [Detail])),
                            PChar(TUIStateLoader.GetMessage('Common.Warning')),
                            MB_OK or MB_ICONWARNING or MB_TOPMOST);
                end);
        end;

    // Финальное прерывание: целевое окно закрыто, продолжать некуда (при
    // простой потере фокуса печать встаёт на паузу - см. TWindowHelper).
    // MessageBox показывается в главном потоке: из рабочего он качает чужую
    // очередь сообщений, а при закрытии приложения блокирует StopActiveThread -
    // в главном потоке его обслужит CheckSynchronize из цикла ожидания
    Context.OnFocusLost :=
        procedure
        begin
            TThread.Synchronize(nil,
                procedure
                begin
                    MessageBox(0,
                        PChar(TUIStateLoader.GetMessage('Macro.TargetWindowClosed')),
                        PChar(TUIStateLoader.GetMessage('Common.Warning')),
                        MB_OK or MB_ICONWARNING or MB_TOPMOST or MB_SETFOREGROUND);
                end);
        end;

    // Возвращаем готовый контекст из метода BuildMacroContext
    Result := Context;
end;

function TSnippetRunner.ValidateBeforeType(const Snippet: TSnippetDTO;
    AAskGuard: Boolean): Boolean;
var
    WarningReason: string;
    UnknownCommands: TArray<string>;
    Findings: TArray<TGuardFinding>;
    I, DangerCount: Integer;
begin
    Result := False;

    if Trim(Snippet.Content).IsEmpty then
    begin
        FAppContext.MessagesHandler.ShowInfo(
            TUIStateLoader.GetMessage('Snippet.NoContentError')
        );
        Exit;
    end;

    // Fail-closed: опечатка в макросе не должна молча печататься в целевое окно
    UnknownCommands := FAppContext.WindowHelper.FindUnknownCommands(Snippet.Content);
    if Length(UnknownCommands) > 0 then
    begin
        FAppContext.MessagesHandler.ShowError(
            TUIStateLoader.GetMessage('Macro.UnknownCommand', [string.Join(', ', UnknownCommands)])
        );
        Exit;
    end;

    // Анализ безопасности
    if not Snippet.IsSecurityCheckIgnored then
    begin
        if FAppContext.SecurityScanner.HasSensitiveData(Snippet.Content, WarningReason) then
        begin
            // Если пользователь нажал "Нет" - прерываем.
            if not FAppContext.MessagesHandler.AskWarning(
                TUIStateLoader.GetMessage('Security.SensitiveDataFound', [WarningReason]),
                TUIStateLoader.GetMessage('Common.Warning')
            ) then Exit;
        end;
    end;

    if AAskGuard then
    begin
        Findings := TTypingGuard.Findings(Snippet.Content, nil);
        DangerCount := 0;
        for I := 0 to High(Findings) do
            if Findings[I].Kind = gfDanger then
                Inc(DangerCount);
        if DangerCount > 0 then
            if not FAppContext.MessagesHandler.AskWarning(
                TTypingGuard.ReportText(Findings, 5) + sLineBreak +
                TUIStateLoader.GetMessage('Guard.ConfirmRun'),
                TUIStateLoader.GetMessage('Common.Warning')
            ) then Exit;
    end;

    Result := True;
end;

function TSnippetRunner.TypeIntoWindow(const Snippet: TSnippetDTO; TargetHWND: HWND): Boolean;
var
    Context: TMacroContext;
    Panel: TMacroStopPanel;
    ShowPanel: Boolean;
    WindowHelper: IWindowHelper;
    TargetInfo: TWindowMonitorInfo;
    Reason: string;
    MatchedHostID: Int64;
    Start: TRunAuditStart;
    RunID: Int64;
    StartTick: DWORD;
begin
    Result := False;
    if not Assigned(GWinMonitor) or not GWinMonitor.TryGetAllowedTarget(TargetHWND, TargetInfo) then
    begin
        FAppContext.MessagesHandler.ShowInfo(TUIStateLoader.GetMessage('Terminal.TargetDenied'));
        Exit;
    end;
    try
        if not AllowsSnippetWindow(FAppContext.DBConnection, Snippet.ID, Snippet.UserID,
            TargetInfo, GWinMonitor.GetVisibleWindowsInfo, Reason, MatchedHostID) then
        begin
            FAppContext.MessagesHandler.ShowInfo(TUIStateLoader.GetMessage(Reason));
            Exit;
        end;
    except
        on E: Exception do
        begin
            FAppContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Terminal.TargetRuleError'));
            Exit;
        end;
    end;

    // Блокируем смену фокуса для нашего процесса (ASFW_ANY = 2)
    // Это не позволит MainForm "выпрыгнуть" вперед при переключении
    LockSetForegroundWindow(LSFW_LOCK);
    Panel := nil;
    WindowHelper := FAppContext.WindowHelper;
    try
        Start := Default(TRunAuditStart);
        Start.SnippetID := Snippet.ID;
        Start.UserID := FUserID;
        Start.HostID := MatchedHostID;
        Start.TargetWindowClass := TargetInfo.WindowClass;
        Start.TargetWindowTitle := TargetInfo.WindowTitle;
        Start.CommandSnapshot := Snippet.Content;
        Start.Mode := rmReal;
        Start.ChainID := ChainAuditID;
        Start.ChainStep := ChainAuditStep;
        RunID := FAppContext.RunAuditService.BeginRun(Start);
        StartTick := GetTickCount;
        Context := BuildMacroContext(Snippet.ID, TargetHWND, RunID);
        SetForegroundWindow(TargetHWND);
        var TickEnd := GetTickCount + 100;
        while (GetForegroundWindow <> TargetHWND) and (GetTickCount < TickEnd) do
            Sleep(5);
        WindowHelper.SetTargetWindow(TargetHWND);

        // Панель Stop имеет смысл только для долгой печати: при 0.5 с
        // пользователь просто не успеет нажать кнопку. В цепочках Stop уже
        // есть на панели прогресса - вторая панель только перекроет её
        ShowPanel := (not TChainRunner.IsChainRunning) and
            (WindowHelper.EstimateTypingMs(Snippet.Content) > MIN_TYPING_STOP_PANEL_MS);
        if ShowPanel then
        begin
            // Владелец - Application, а не nil: при закрытии приложения
            // посреди печати MacroThread пропускает OnTypingFinished
            // (guard Application.Terminated), и Release из замыкания
            // не выполняется - панель без владельца утекала целиком
            // (форма + замыкание $ActRec). Application освободит её в
            // DestroyComponents при финализации, когда WindowHelper.Shutdown
            // уже остановил поток, поэтому гонок нет
            Panel := TMacroStopPanel.Create(Application);
            // Кнопка сработает после освобождения TSnippetRunner: замыканию
            // нельзя захватывать Self (FAppContext) - только локальный интерфейс
            Panel.Initialize(Snippet.Title,
                procedure
                begin
                    WindowHelper.CancelTyping;
                end,
                Context);
            Context.OnTypingFinished :=
                procedure
                begin
                    if Assigned(Panel) then
                    begin
                        Panel.StopTracking;
                        Panel.Hide;
                        Panel.Release;
                    end;
                end;
        end;

        try
            WindowHelper.TypeTextIntoWindowWithContext(Snippet.Content, Context);
            Result := True;

            if ShowPanel then
            begin
                if WindowHelper.IsTypingBusy then
                    Panel.ShowNoActivate
                else
                    FreeAndNil(Panel);
            end;
        except
            FreeAndNil(Panel);
            Context.RunFailed := True;
            raise;
        end;
    finally
        LockSetForegroundWindow(LSFW_UNLOCK);
    end;
end;

function TSnippetRunner.PickTargetWindow(out TargetHWND: HWND): Boolean;
var
    TargetWindow: TWindowMonitorInfo;
begin
    Result := SelectTargetWindow(TargetWindow);
    if Result then
        TargetHWND := TargetWindow.HWND;
end;

function TSnippetRunner.IsTypingBlocked: Boolean;
begin
    Result := FAppContext.WindowHelper.IsTypingBusy and
        (not TChainRunner.IsChainRunning);
    if Result then
        FAppContext.MessagesHandler.ShowInfo(
            TUIStateLoader.GetMessage('Macro.TypingInProgress')
        );
end;

procedure TSnippetRunner.ExecuteSnippet(const Snippet: TSnippetDTO);
var
    TargetWindow: TWindowMonitorInfo;
begin
    CheckUIThread;
    // Защита от повторного входа: диалоги ниже прокачивают очередь сообщений,
    // так что второй вызов возможен, пока предыдущий макрос ещё печатается
    if IsExecuting then
    begin
        {$IFDEF DEBUG}
        OutputDebugString('[SnippetRunner] ExecuteSnippet re-entry blocked');
        {$ENDIF}
        Exit;
    end;

    IsExecuting := True;
    try
        if IsTypingBlocked then
            Exit;

        if not ValidateBeforeType(Snippet, False) then
            Exit;

        // Выбор окна
        if not SelectTargetWindow(TargetWindow) then
            Exit;

        DoExecuteInWindow(Snippet, TargetWindow.HWND);
    finally
        IsExecuting := False;
    end;
end;

function TSnippetRunner.ExecuteSnippetInWindow(const Snippet: TSnippetDTO; TargetHWND: HWND): Boolean;
begin
    Result := False;
    CheckUIThread;
    // Защита от повторного входа: см. ExecuteSnippet
    if IsExecuting then
    begin
        {$IFDEF DEBUG}
        OutputDebugString('[SnippetRunner] ExecuteSnippetInWindow re-entry blocked');
        {$ENDIF}
        Exit;
    end;

    IsExecuting := True;
    try
        if IsTypingBlocked then
            Exit;

        Result := DoExecuteInWindow(Snippet, TargetHWND);
    finally
        IsExecuting := False;
    end;
end;

function TSnippetRunner.DoExecuteInWindow(const Snippet: TSnippetDTO; TargetHWND: HWND): Boolean;
begin
    Result := False;
    if not ValidateBeforeType(Snippet, True) then
        Exit;

    if not IsWindow(TargetHWND) then
    begin
        FAppContext.MessagesHandler.ShowInfo(
            TUIStateLoader.GetMessage('Terminal.WindowNoLongerExists')
        );
        Exit;
    end;

    Result := TypeIntoWindow(Snippet, TargetHWND);
end;

procedure TSnippetRunner.DryRunSnippet(const Snippet: TSnippetDTO);
var
    TargetWindow: TWindowMonitorInfo;
begin
    CheckUIThread;
    // Защита от повторного входа: см. ExecuteSnippet
    if IsExecuting then
    begin
        {$IFDEF DEBUG}
        OutputDebugString('[SnippetRunner] DryRunSnippet re-entry blocked');
        {$ENDIF}
        Exit;
    end;

    IsExecuting := True;
    try
        if IsTypingBlocked then
            Exit;

        if not ValidateBeforeType(Snippet, False) then
            Exit;

        // mrOk - «Запустить» в предпросмотре: сниппет выполняется по-настоящему
        if ShowDryRunForm(Snippet, FAppContext) <> mrOk then
            Exit;

        // Пока открыт предпросмотр, могла начаться печать из цепочки
        if IsTypingBlocked then
            Exit;

        if not SelectTargetWindow(TargetWindow) then
            Exit;

        TypeIntoWindow(Snippet, TargetWindow.HWND);
    finally
        IsExecuting := False;
    end;
end;

end.

