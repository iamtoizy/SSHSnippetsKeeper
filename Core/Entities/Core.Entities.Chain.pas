unit Core.Entities.Chain;

interface

uses
    MacroInputTypes,
    System.Classes,
    System.SysUtils
    ;

const
    CHAINS_ROOT_NODE_ID = -4;
    CHAIN_NODE_ID_BASE = 1000000;

    // Пределы шага (v17): таймаут не длиннее {SLEEP}, значения переменных
    // не раздувают строку шага
    CHAIN_STEP_MAX_TIMEOUT_MS = 600000;
    CHAIN_STEP_MAX_VARS = 16;
    CHAIN_VAR_VALUE_MAX = 1000;

type
    TChainDTO = record
        ID: Integer;
        UserID: Integer;
        Name: string;
        CreatedAt: Int64;
        // v14: после шага жмётся Enter, если сниппет сам им не кончается
        AutoEnter: Boolean;
    end;

    // v17 (Chains 2.0): шаг знает свой таймаут печати, целевое окно и
    // переменные; ошибка шага может не останавливать цепочку
    TChainStepDTO = record
        ID: Integer;
        ChainID: Integer;
        Position: Integer;
        SnippetID: Integer;
        SnippetTitle: string;
        PauseMs: Integer;
        // 0 = стандартный лимит (STEP_STALL_TIMEOUT_MS в ChainRunnerController)
        TimeoutMs: Integer;
        // '' = общее окно цепочки; иначе класс окна или часть заголовка
        TargetWindow: string;
        // Продолжить цепочку после ошибки этого шага
        ContinueOnError: Boolean;
        // Строки "ИМЯ=значение"; значения резолвятся на старте шага
        Vars: string;
    end;

// Чистка списка присваиваний шага "ИМЯ=значение" (перевод строки - разделитель):
// trim, пропуск пустых и строк без '=', лимит количества и размера значения.
// Валидные имена проверяет IsValidChainVarName - неверные строки отбрасываются,
// чтобы опечатка не молча ломала печать следующего шага
function NormalizeChainVars(const AVars: string): string;

// Присваивания шага резолвятся в момент старта шага: значение с макросом
// ({DATETIME}, {ENV}, {CVAR} и т.д.) вычисляется заранее.
// AMacroEngine - TMacroEngine (Object, чтобы не тянуть MacroEngine в interface)
function ResolveChainVars(const AVars: string; const APrior: TArray<string>;
    AMacroEngine: TObject): TArray<string>;

implementation

uses
    MacroEngine
    ;

function NormalizeChainVars(const AVars: string): string;
var
    Lines: TStringList;
    Entry, Name, Value: string;
    I, P, Kept: Integer;
begin
    Result := '';
    Lines := TStringList.Create;
    try
        Lines.Text := StringReplace(AVars, #13#10, #10, [rfReplaceAll]);
        Kept := 0;
        for I := 0 to Lines.Count - 1 do
        begin
            Entry := Trim(Lines[I]);
            if Entry = '' then
                Continue;

            P := Pos('=', Entry);
            if P <= 1 then
                Continue;

            Name := Copy(Entry, 1, P - 1);
            Value := Copy(Entry, P + 1, MaxInt);
            if (not IsValidChainVarName(Trim(Name))) or
                (Length(Value) > CHAIN_VAR_VALUE_MAX) then
                Continue;

            if Kept >= CHAIN_STEP_MAX_VARS then
                Break;
            Inc(Kept);

            if Result <> '' then
                Result := Result + #10;
            Result := Result + Trim(Name) + '=' + Trim(Value);
        end;
    finally
        Lines.Free;
    end;
end;

function ResolveChainVars(const AVars: string; const APrior: TArray<string>;
    AMacroEngine: TObject): TArray<string>;
var
    Lines: TStringList;
    Entry: string;
    Engine: TMacroEngine;
    Ctx: TMacroContext;
begin
    Result := APrior;
    if Trim(AVars) = '' then
        Exit;

    Lines := TStringList.Create;
    try
        Lines.Text := StringReplace(AVars, #13#10, #10, [rfReplaceAll]);
        if Lines.Count = 0 then
            Exit;

        Engine := TMacroEngine(AMacroEngine);
        Ctx := TMacroContext.Create;
        try
            // Присваивания видят переменные предыдущих шагов: {CVAR} в
            // значении читает накопленное, DryRun не нужен - значения
            // вычисляются без печати и без потребления COUNTER (контекст
            // не связан со сниппетом, COUNTER в значении переменной не имеет смысла)
            Ctx.Variables := APrior;
            for Entry in Lines do
            begin
                if Pos('=', Entry) <= 0 then
                    Continue;
                // Резолвим макросы значения через движок; пустой результат -
                // тоже допустимое значение переменной
                Result := Result + [Engine.ResolveSingleLine(Entry, Ctx)];
            end;
        finally
            Ctx.Free;
        end;
    finally
        Lines.Free;
    end;
end;

end.
