unit ChainRunnerController;

interface

uses
    Core.Entities.Chain,
    Core.Entities.SavedQuery,
    Core.Entities.Snippet,
    Core.Interfaces.App,
    System.SysUtils,
    Vcl.Forms,
    Winapi.Windows
    ;

type
    TChainRunner = class
    private class var
        FRunning: Boolean;
        FStopRequested: Boolean;
        FOnStarted: TProc;
        FOnFinished: TProc;
    private
    class procedure RunSteps(
        AppContext: IAppContext;
        const PanelCaption, SequenceName: string;
        const Steps: TArray<TChainStepDTO>;
        RunnerUserID: Integer;
        TargetHWND: HWND;
        AutoEnter: Boolean); static;
    // Окно шага: подстрока заголовка (без учёта регистра) или класс среди
    // разрешённых окон; 0 - не найдено
    class function FindStepTargetWindow(const APattern: string): HWND; static;
    // Строка аудита таймаут-шага (status='unknown') закрывается как failed
    class procedure MarkChainStepFailed(AppContext: IAppContext;
        ChainID, ChainStep: Integer); static;
    public
        class function IsChainRunning: Boolean; static;
        class procedure RequestStop; static;
        class property OnStarted: TProc read FOnStarted write FOnStarted;
        class property OnFinished: TProc read FOnFinished write FOnFinished;
        class function EncodeChainNodeID(ChainID: Integer): Integer; static;
        class function TryGetChainID(NodeValue: Integer; out ChainID: Integer): Boolean; static;
        class procedure ExecuteChain(AppContext: IAppContext; ChainID: Integer); static;
        class procedure ExecuteSnippetSequence(AppContext: IAppContext; const Snippets: TArray<TSnippetDTO>); static;
    end;

implementation

uses
    ChainRunPanelUI,
    Common.Localization,
    Core.Entities.RunAudit,
    Core.Interfaces.Automation,
    Core.Interfaces.Services,
    MacroEngine,
    SnippetRunner,
    System.Classes,
    System.Math,
    WindowMonitor
    ;

const
    // Сколько мс шаг может не подавать признаков жизни (не пауза фокуса,
    // не остаток SLEEP, не огромный KEYDELAY), прежде чем он считается
    // зависшим и его печать отменяется; шаг переопределяет поле TimeoutMs
    DEFAULT_STEP_STALL_TIMEOUT_MS = 20000;
    // После CancelTyping даём потоку ограниченное время на выход
    STEP_STALL_KILL_WAIT_MS = 5000;

{ TChainRunner }

class function TChainRunner.IsChainRunning: Boolean;
begin
    Result := FRunning;
end;

class procedure TChainRunner.RequestStop;
begin
    FStopRequested := True;
end;

class function TChainRunner.EncodeChainNodeID(ChainID: Integer): Integer;
begin
    Result := -(CHAIN_NODE_ID_BASE + ChainID);
end;

class function TChainRunner.TryGetChainID(NodeValue: Integer; out ChainID: Integer): Boolean;
begin
    // Диапазон умных папок (SAVED_QUERY_NODE_ID_BASE) в цепочки не попадает
    Result := (NodeValue <= CHAIN_NODE_ID_BASE * -1) and
              (NodeValue > SAVED_QUERY_NODE_ID_BASE * -1);
    if Result then
        ChainID := (NodeValue * -1) - CHAIN_NODE_ID_BASE;
end;

class procedure TChainRunner.ExecuteChain(AppContext: IAppContext; ChainID: Integer);
var
    Chain: TChainDTO;
    Steps: TArray<TChainStepDTO>;
    TargetHWND: HWND;
begin
    if FRunning then
    begin
        AppContext.MessagesHandler.ShowInfo(TUIStateLoader.GetMessage('Chains.Run.ErrorActive'));
        Exit;
    end;

    if TSnippetRunner.IsExecuting then
        Exit;

    Chain := AppContext.ChainService.GetChainByID(ChainID);
    if Chain.ID = 0 then
        Exit;

    Steps := AppContext.ChainService.GetSteps(ChainID);
    if Length(Steps) = 0 then
    begin
        AppContext.MessagesHandler.ShowInfo(TUIStateLoader.GetMessage('Chains.Run.Empty', [Chain.Name]));
        Exit;
    end;

    FRunning := True;
    try
        // Целевое окно спрашиваем один раз: шаг без своего TargetWindow
        // печатает сюда; шаг с TargetWindow выбирает окно по подстроке
        // в момент своего старта
        with TSnippetRunner.Create(Chain.UserID, AppContext) do
        try
            if not PickTargetWindow(TargetHWND) then
                Exit;
        finally
            Free;
        end;

        if Assigned(FOnStarted) then
            FOnStarted;
        try
            RunSteps(AppContext, TUIStateLoader.GetMessage('Chains.Run.PanelTitle'), Chain.Name,
                Steps, Chain.UserID, TargetHWND, Chain.AutoEnter);
        finally
            if Assigned(FOnFinished) then
                FOnFinished;
        end;
    finally
        FRunning := False;
    end;
end;

class procedure TChainRunner.ExecuteSnippetSequence(AppContext: IAppContext; const Snippets: TArray<TSnippetDTO>);
var
    Steps: TArray<TChainStepDTO>;
    TargetHWND: HWND;
    I: Integer;
    PanelCaption: string;
begin
    if FRunning then
    begin
        AppContext.MessagesHandler.ShowInfo(TUIStateLoader.GetMessage('MultiSelect.RunSequence.ErrorActive'));
        Exit;
    end;

    if TSnippetRunner.IsExecuting then
        Exit;

    if Length(Snippets) = 0 then
        Exit;

    FRunning := True;
    try
        with TSnippetRunner.Create(Snippets[0].UserID, AppContext) do
        try
            if not PickTargetWindow(TargetHWND) then
                Exit;
        finally
            Free;
        end;

        SetLength(Steps, Length(Snippets));
        for I := 0 to High(Snippets) do
        begin
            Steps[I] := Default(TChainStepDTO);
            Steps[I].Position := I + 1;
            Steps[I].SnippetID := Snippets[I].ID;
            Steps[I].PauseMs := 0;
        end;

        PanelCaption := TUIStateLoader.GetMessage('MultiSelect.RunSequence.PanelTitle');

        if Assigned(FOnStarted) then
            FOnStarted;
        try
            RunSteps(AppContext, PanelCaption, PanelCaption, Steps, 0, TargetHWND, True);
        finally
            if Assigned(FOnFinished) then
                FOnFinished;
        end;
    finally
        FRunning := False;
    end;
end;

class procedure TChainRunner.RunSteps(
    AppContext: IAppContext;
    const PanelCaption, SequenceName: string;
    const Steps: TArray<TChainStepDTO>;
    RunnerUserID: Integer;
    TargetHWND: HWND;
    AutoEnter: Boolean);
var
    Panel: TChainRunPanel;
    I: Integer;
    Snippet: TSnippetDTO;
    RunnerID: Integer;
    StopReason: string;
    FailedSteps: Integer;
    SkippedAfterFailure: Boolean;
    StepFailed: Boolean;
    RemainingPause, PauseShownSec: Integer;
    SnapPaused, SnapSleepMs, SnapTyped, SnapTotal, SnapKeyDelay: Integer;
    StepTimeout: Integer;
    LastTyped: Integer;
    LastChangedTick, StallDeadline: DWORD;
    Engine: TMacroEngine;
    ChainVars: TArray<string>;
    StepVars: TArray<string>;
    VarEntry: string;
    StepTarget: string;
begin
    Panel := TChainRunPanel.Create(nil);
    Engine := TMacroEngine.Create;
    try
        Panel.Initialize(PanelCaption, SequenceName, Length(Steps));
        // NOACTIVATE: фокус остаётся у целевого окна, иначе первый шаг
        // цепочки печатается не туда
        Panel.ShowNoActivate;
        Panel.Update;
        Panel.EnsureTopMost;

        FStopRequested := False;
        StopReason := '';
        FailedSteps := 0;
        SkippedAfterFailure := False;
        ChainVars := nil;
        for I := 0 to High(Steps) do
        begin
            if Panel.StopRequested or FStopRequested then
                Break;

            // Ошибка предыдущего шага без continue-on-error уже остановила
            // бы цепочку; сюда попадаем только после шага с continue-on-error
            Snippet := AppContext.SnippetService.GetSnippetByID(Steps[I].SnippetID);
            if Snippet.ID = 0 then
            begin
                if Steps[I].ContinueOnError then
                begin
                    Inc(FailedSteps);
                    SkippedAfterFailure := True;
                    Continue;
                end;
                StopReason := TUIStateLoader.GetMessage('Chains.Run.ErrorMissingSnippet', [I + 1]);
                Break;
            end;

            // Шаг со своим окном: подстрока заголовка или класс; не нашли -
            // это ошибка шага (для continue-on-error - пропуск, иначе стоп)
            StepTarget := Trim(Steps[I].TargetWindow);
            if StepTarget <> '' then
                TargetHWND := FindStepTargetWindow(StepTarget);
            if (StepTarget <> '') and (TargetHWND = 0) then
            begin
                if Steps[I].ContinueOnError then
                begin
                    Inc(FailedSteps);
                    SkippedAfterFailure := True;
                    Continue;
                end;
                StopReason := TUIStateLoader.GetMessage('Chains.Run.ErrorStepWindow', [I + 1, StepTarget]);
                Break;
            end;

            if not IsWindow(TargetHWND) then
            begin
                StopReason := TUIStateLoader.GetMessage('Chains.Run.ErrorWindow');
                Break;
            end;

            Panel.SetStep(I + 1, Length(Steps), Snippet.Title);

            RunnerID := RunnerUserID;
            if RunnerID <= 0 then
                RunnerID := Snippet.UserID;

            // Авто-Enter: TypeRawText сжимает CRLF в один Enter, но
            // одиночный #10 проще и раньше EndsTypingWithEnter-проверки
            if AutoEnter and (Snippet.Content <> '') and
                (not AppContext.WindowHelper.EndsTypingWithEnter(Snippet.Content)) then
                Snippet.Content := Snippet.Content + #10;

            // Переменные: присваивания шага резолвятся в момент старта шага
            // ({DATETIME}, {ENV}, {CVAR} от предыдущих шагов) поверх уже
            // накопленных; следующие шаги и сам текст сниппета через
            // {CVAR:ИМЯ} видят обновлённые значения
            StepVars := ResolveChainVars(Steps[I].Vars, ChainVars, Engine);
            ChainVars := StepVars;

            StepFailed := False;
            with TSnippetRunner.Create(RunnerID, AppContext) do
            try
                ChainAuditID := Steps[I].ChainID;
                ChainAuditStep := Steps[I].Position;
                ChainVariables := StepVars;
                if not ExecuteSnippetInWindow(Snippet, TargetHWND) then
                    StepFailed := True;
            finally
                Free;
            end;

            LastTyped := -1;
            LastChangedTick := GetTickCount;
            Panel.SetTypingStatus(0, 0, 0, 0);
            // 0 = стандартный лимит, иначе настройка шага (мс)
            StepTimeout := Max(0, Steps[I].TimeoutMs);
            if StepTimeout = 0 then
                StepTimeout := DEFAULT_STEP_STALL_TIMEOUT_MS;
            while AppContext.WindowHelper.IsTypingBusy and not (Panel.StopRequested or FStopRequested) do
            begin
                Sleep(30);
                Application.ProcessMessages;
                CheckSynchronize;

                // Снимок живой печати: индикация в панели + детектор зависания
                if AppContext.WindowHelper.GetTypingSnapshot(
                    SnapPaused, SnapSleepMs, SnapTyped, SnapTotal, SnapKeyDelay) then
                begin
                    Panel.SetTypingStatus(SnapPaused, SnapSleepMs, SnapTyped, SnapTotal);

                    // Прогресс = растущий TypedChars; пауза фокуса, остаток
                    // SLEEP и KEYDELAY больше таймаута зависанием не считаются
                    if (SnapPaused = 0) and (SnapSleepMs <= 0) and
                        (SnapKeyDelay < StepTimeout) and (SnapTyped <> LastTyped) then
                    begin
                        LastTyped := SnapTyped;
                        LastChangedTick := GetTickCount;
                    end;

                    if GetTickCount - LastChangedTick > DWORD(StepTimeout) then
                    begin
                        StepFailed := True;
                        StopReason := TUIStateLoader.GetMessage('Chains.Run.ErrorStalledStep', [I + 1]);
                        AppContext.WindowHelper.CancelTyping;
                        StallDeadline := GetTickCount + STEP_STALL_KILL_WAIT_MS;
                        while AppContext.WindowHelper.IsTypingBusy do
                        begin
                            Sleep(20);
                            Application.ProcessMessages;
                            CheckSynchronize;
                            if GetTickCount >= StallDeadline then
                                Break;
                        end;
                        Break;
                    end;
                end
                else
                begin
                    // Снимок False = наш поток уже допечатал и освободил
                    // контекст; занятость держит отставший detached-поток
                    // (Executor отрезан - печатать он не может), шаг готов
                    Break;
                end;
            end;

            if StepFailed and (StopReason <> '') then
            begin
                // Таймаут шага: строка аудита останется 'unknown' (печать
                // отменена до финального статуса) - помечаем как failed
                // по chain_id/chain_step
                MarkChainStepFailed(AppContext, Steps[I].ChainID, Steps[I].Position);
            end;

            if StepFailed and (StopReason <> '') and (not Steps[I].ContinueOnError) then
                Break;

            // Ошибка шага с continue-on-error (включая таймаут): цепочка
            // продолжается, ошибка попадёт в итоговую сводку
            if StepFailed then
            begin
                Inc(FailedSteps);
                SkippedAfterFailure := True;
                // StopReason - локальная диагностика таймаута; для
                // continue-on-error это не стоп цепочки
                StopReason := '';
            end;

            if Panel.StopRequested or FStopRequested then
            begin
                AppContext.WindowHelper.CancelTyping;
                StallDeadline := GetTickCount + STEP_STALL_KILL_WAIT_MS;
                while AppContext.WindowHelper.IsTypingBusy do
                begin
                    Sleep(20);
                    Application.ProcessMessages;
                    CheckSynchronize;
                    if GetTickCount >= StallDeadline then
                        Break;
                end;
                Break;
            end;

            RemainingPause := Max(0, Steps[I].PauseMs);
            if RemainingPause > 0 then
            begin
                Panel.SetTypingStatus(0, RemainingPause, 0, 0);
                PauseShownSec := RemainingPause div 1000;
                while (RemainingPause > 0) and not (Panel.StopRequested or FStopRequested) do
                begin
                    Sleep(30);
                    Dec(RemainingPause, 30);
                    if RemainingPause < 0 then
                        RemainingPause := 0;
                    if RemainingPause div 1000 <> PauseShownSec then
                    begin
                        PauseShownSec := RemainingPause div 1000;
                        Panel.SetTypingStatus(0, RemainingPause, 0, 0);
                    end;
                    Application.ProcessMessages;
                end;
            end;
        end;

        // Сводка continue-on-error: часть шагов упала, цепочка дошла до конца
        if (StopReason = '') and (FailedSteps > 0) then
            StopReason := TUIStateLoader.GetMessage('Chains.Run.SummaryFailedSteps', [FailedSteps]);

    finally
        Engine.Free;
        Panel.Free;
    end;

    // Диалог ошибки - после Panel.Free: панель TopMost и перекрыла бы его
    if StopReason <> '' then
        AppContext.MessagesHandler.ShowError(StopReason);
end;

// Подбор окна шага: подстрока заголовка (без учёта регистра) или класс.
// Только разрешённые монитором окна: печать в чужое окно всё равно встала
// бы на паузу
class function TChainRunner.FindStepTargetWindow(const APattern: string): HWND;
var
    Windows: TArray<TWindowMonitorInfo>;
    I: Integer;
begin
    Result := 0;
    Windows := GWinMonitor.GetVisibleWindowsInfo;
    for I := 0 to High(Windows) do
    begin
        // TryGetAllowedTarget принимает var Info: перечитывает класс/заголовок
        if not GWinMonitor.TryGetAllowedTarget(Windows[I].HWND, Windows[I]) then
            Continue;
        if (Pos(APattern, Windows[I].WindowTitle) > 0) or SameText(APattern, Windows[I].WindowClass) then
            Exit(Windows[I].HWND);
    end;
end;

// Таймаут шага отменяет печать до финального статуса: строка аудита
// остаётся 'unknown'. Ищем последнюю строку с этим chain_id/chain_step
// и закрываем её как failed
class procedure TChainRunner.MarkChainStepFailed(AppContext: IAppContext;
    ChainID, ChainStep: Integer);
var
    Audit: IRunAuditService;
    Filter: TRunAuditFilter;
    Runs: TArray<TRunAuditRecord>;
    Finish: TRunAuditFinish;
begin
    Audit := AppContext.RunAuditService;
    if Audit = nil then
        Exit;

    Filter := Default(TRunAuditFilter);
    Filter.ChainID := ChainID;
    Filter.ChainStep := ChainStep;
    Runs := Audit.Query(Filter);
    if (Length(Runs) = 0) or (Runs[0].Status <> rsUnknown) then
        Exit;

    Finish := Default(TRunAuditFinish);
    Finish.Status := rsFailed;
    Audit.FinishRun(Runs[0].ID, Finish);
end;

end.
