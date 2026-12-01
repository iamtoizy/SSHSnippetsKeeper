unit MacroActions;

interface

uses
    MacroInputTypes
    ;

type
    TLocalAction = class(TScriptAction)
    private
        FShell, FCommand: string;
        FSingleLine: Boolean;
        function IsCanceled: Boolean;
    public
        constructor Create(Context: TMacroContext; const Shell, Command: string; SingleLine: Boolean);
        procedure Execute; override;
    end;

    TInputAction = class(TScriptAction)
    private
        FPrompt: string;
        FInputType: TMacroInputType;
        FDefaultValue: string;
        FPreCollectedValue: string;
        FHasPreCollectedValue: Boolean;
        function PromptUser(const APrompt: string): string;
        function ConfirmUser(const APrompt: string): Boolean;
    public
        constructor Create(Context: TMacroContext; const Prompt: string; InputType: TMacroInputType; const DefaultValue: string);
        procedure SetPreCollectedValue(const Value: string);
        function GetPrompt: string;
        function GetInputType: TMacroInputType;
        function GetDefaultValue: string;
        procedure Execute; override;
        function ProgressUnits: Integer; override;
    end;

implementation

uses
    Common.Helpers,
    Common.Localization,
    System.Classes,
    System.SysUtils,
    System.SyncObjs
    ;

constructor TLocalAction.Create(Context: TMacroContext; const Shell, Command: string; SingleLine: Boolean);
begin
    inherited Create(Context);
    FShell := Shell;
    FCommand := Command;
    FSingleLine := SingleLine;
end;

function TLocalAction.IsCanceled: Boolean;
begin
    Result := (TInterlocked.CompareExchange(FContext.Canceled, 0, 0) <> 0) or
        (not TThread.CurrentThread.ExternalThread and TThread.CheckTerminated);
end;

procedure TLocalAction.Execute;
var
    Confirm: TConfirmCallback;
    Executor: ITextExecutor;
    Output, Prompt: string;
    OnError: TProc<string>;
    CapturedCode: Integer;
    CapturedSet: Boolean;
begin
    CapturedCode := 0;
    CapturedSet := False;
    if not Assigned(FContext) or FContext.DryRun or IsCanceled then
        Exit;
    if FSingleLine then
        Prompt := TUIStateLoader.GetMessage('Macro.LocalConfirmSingle', [FShell])
    else
        Prompt := TUIStateLoader.GetMessage('Macro.LocalConfirm', [FShell]);
    try
        if Prompt.StartsWith('[ERROR:') or Prompt.StartsWith('[FORMAT ERROR:') then
            raise Exception.Create(Prompt);
        Confirm := FContext.OnConfirm;
        if not Assigned(Confirm) or not Confirm(Prompt + sLineBreak + sLineBreak + FCommand) then
        begin
            TInterlocked.Exchange(FContext.Canceled, 1);
            Exit;
        end;
        if IsCanceled or not CaptureLocalStdout(FCommand, FShell = 'PS',
            function: Boolean
            begin
                Result := IsCanceled;
            end, Output, FContext.LocalOptions, CapturedCode, CapturedSet) then
            Exit;
        if CapturedSet then
        begin
            FContext.LocalExitCode := CapturedCode;
            FContext.LocalExitCodeSet := True;
        end;
        if Output.EndsWith(#13#10) then
            SetLength(Output, Length(Output) - 2)
        else if Output.EndsWith(#13) or Output.EndsWith(#10) then
            SetLength(Output, Length(Output) - 1);
        if FSingleLine and ((Pos(#13, Output) > 0) or (Pos(#10, Output) > 0)) then
            raise Exception.Create(TUIStateLoader.GetMessage('Macro.LocalMultilineOutput'));
    except
        on E: Exception do
        begin
            if not IsCanceled then
            begin
                OnError := FContext.OnLocalError;
                if Assigned(OnError) then
                    OnError(E.Message);
            end;
            raise;
        end;
    end;
    Executor := FContext.Executor;
    if (Output <> '') and not IsCanceled and Assigned(Executor) then
        Executor.TypeRawText(Output, FContext);
end;

{ TInputAction }

constructor TInputAction.Create(Context: TMacroContext; const Prompt: string; InputType: TMacroInputType; const DefaultValue: string);
begin
    inherited Create(Context);
    FPrompt := Prompt;
    FInputType := InputType;
    FDefaultValue := DefaultValue;
    FHasPreCollectedValue := False;
end;

procedure TInputAction.SetPreCollectedValue(const Value: string);
begin
    FPreCollectedValue := Value;
    FHasPreCollectedValue := True;
end;

function TInputAction.GetDefaultValue: string;
begin
    Result := FDefaultValue;
end;

function TInputAction.GetInputType: TMacroInputType;
begin
    Result := FInputType;
end;

function TInputAction.GetPrompt: string;
begin
    Result := FPrompt;
end;

function TInputAction.PromptUser(const APrompt: string): string;
var
    Res: string;
    OnInput: TInputCallback;
begin
    // Снимок коллбэка в локальную переменную: Detach обнуляет поле из
    // главного потока, а замыкание Synchronize может исполниться уже
    // после этого - nil-вызов уронил бы поток (RTE 216)
    OnInput := FContext.OnInput;
    if TThread.CurrentThread.ThreadID = MainThreadID then
        Exit(OnInput(APrompt));
    TThread.Synchronize(nil,
        procedure
        begin
            if Assigned(OnInput) and
                (TInterlocked.CompareExchange(FContext.Canceled, 0, 0) = 0) then
                Res := OnInput(APrompt);
        end);
    Result := Res;
end;

function TInputAction.ConfirmUser(const APrompt: string): Boolean;
var
    Res: Boolean;
    OnConfirm: TConfirmCallback;
begin
    Res := False;
    OnConfirm := FContext.OnConfirm;
    if TThread.CurrentThread.ThreadID = MainThreadID then
        Exit(OnConfirm(APrompt));
    TThread.Synchronize(nil,
        procedure
        begin
            if Assigned(OnConfirm) and
                (TInterlocked.CompareExchange(FContext.Canceled, 0, 0) = 0) then
                Res := OnConfirm(APrompt);
        end);
    Result := Res;
end;

procedure TInputAction.Execute;
var
    S: string;
begin
    // Confirm всегда спрашивается в потоке: PreCollectInputs его пропускает
    if FInputType = mitConfirm then
    begin
        if Assigned(FContext.OnConfirm) then
        begin
            if not ConfirmUser(FPrompt) then
                TInterlocked.Exchange(FContext.Canceled, 1);
        end;
        Exit; // НЕ печатаем ничего в терминал!
    end;

    // Стандартная обработка для остальных типов
    if FHasPreCollectedValue then
    begin
        if Assigned(FContext.Executor) then
            FContext.Executor.TypeRawText(FPreCollectedValue, FContext);
    end
    else
    begin
        if not Assigned(FContext.OnInput) then
            Exit;

        S := PromptUser(FPrompt);
        if Assigned(FContext.Executor) then
            FContext.Executor.TypeRawText(S, FContext);
    end;
end;

function TInputAction.ProgressUnits: Integer;
begin
    // Значение по умолчанию наиболее вероятный вариант, если ввод не собран
    if FHasPreCollectedValue then
        Result := Length(FPreCollectedValue)
    else
        Result := Length(FDefaultValue);
end;

end.
