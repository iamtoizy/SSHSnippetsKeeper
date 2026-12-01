unit DenyPolicyService;

// Deny-политика как код: чтение/запись JSON-файла ssk-deny-set, строгая
// валидация для CI и проверка заголовка окна без запуска GUI.
// Формат файла фиксирован, чтобы политику можно было хранить в Git и
// проверять командой -check-deny. Санитизация здесь строгая: битый regex
// или пустой pattern - ошибка, а не молчаливое удаление правила.

interface

uses
    Core.Interfaces.Settings,
    System.SysUtils
    ;

const
    DENY_SET_FORMAT = 'ssk-deny-set';
    DENY_SET_VERSION = 1;
    DENY_CHECK_FORMAT = 'ssk-deny-check';
    DENY_CHECK_VERSION = 1;

type
    // Совпавшее правило в результате проверки заголовка
    TDenyPolicyMatch = record
        Name: string;
        Pattern: string;
    end;

    TDenyPolicyService = record
    public
        // Читает файл и разбирает JSON. False - файл не найден, JSON битый
        // или политика не прошла Validate; AErrors содержит причины
        class function LoadFromFile(const AFileName: string;
            out APolicy: TDenyRuleSet; out AErrors: TArray<string>): Boolean; static;
        class function LoadFromJson(const AJson: string;
            out APolicy: TDenyRuleSet; out AErrors: TArray<string>): Boolean; static;

        // Проверяет структуру и regex, попутно обрезая пробелы в имени
        // политики, именах и шаблонах правил. Дубликаты имён (без учёта
        // регистра) отклоняются: иначе matchedRules неоднозначен
        class function Validate(var APolicy: TDenyRuleSet;
            out AErrors: TArray<string>): Boolean; static;

        // Пишет политику в UTF-8 JSON. Вызывающий код должен сначала
        // проверить её через Validate
        class function SaveToFile(const AFileName: string;
            const APolicy: TDenyRuleSet): Boolean; static;
        class function ToJson(const APolicy: TDenyRuleSet): string; static;

        // Все включённые правила, совпавшие с заголовком. Семантика та же,
        // что у TProcessProfile.EvaluateGlobalDeny: пустые pattern и
        // выключенные правила пропускаются, регистр зависит от правила
        class function TestTitle(const ATitle: string;
            const ARules: TArray<TGlobalTitleDenyRule>;
            out AMatches: TArray<TDenyPolicyMatch>): Boolean; static;

        // Импорт политики в настройки: именованный набор создаётся или
        // заменяется по имени, активный набор и глобальный гейт обновляются.
        // Это осознанное применение политики, а не черновик редактора
        class procedure ApplyToSettings(var ASettings: TAppSettings;
            const APolicy: TDenyRuleSet); static;

        // JSON-контракт -check-deny. При ошибках blocked всегда False,
        // а ошибки попадают в массив errors
        class function CheckToJson(const AFileName: string;
            const APolicy: TDenyRuleSet; const ATitle: string;
            const AErrors: TArray<string>): string; static;
    end;

implementation

uses
    Common.RegexSafety,
    System.Classes,
    System.IOUtils,
    System.JSON,
    System.RegularExpressions
    ;

function JsonString(const AObj: TJSONObject; const AName: string): string;
var
    Value: TJSONValue;
begin
    Result := '';
    Value := AObj.GetValue(AName);
    if Value is TJSONString then
        Result := TJSONString(Value).Value;
end;

function JsonBool(const AObj: TJSONObject; const AName: string;
    ADefault: Boolean): Boolean;
var
    Value: TJSONValue;
begin
    Result := ADefault;
    Value := AObj.GetValue(AName);
    if Value is TJSONBool then
        Result := TJSONBool(Value).AsBoolean;
end;

function JsonInt(const AObj: TJSONObject; const AName: string;
    ADefault: Integer): Integer;
var
    Value: TJSONValue;
begin
    Result := ADefault;
    Value := AObj.GetValue(AName);
    if Value is TJSONNumber then
        Result := TJSONNumber(Value).AsInt;
end;

procedure AddError(var AErrors: TArray<string>; const AError: string);
begin
    SetLength(AErrors, Length(AErrors) + 1);
    AErrors[High(AErrors)] := AError;
end;

class function TDenyPolicyService.LoadFromFile(const AFileName: string;
    out APolicy: TDenyRuleSet; out AErrors: TArray<string>): Boolean;
var
    Text: string;
begin
    APolicy := Default(TDenyRuleSet);
    SetLength(AErrors, 0);

    if not FileExists(AFileName) then
    begin
        AddError(AErrors, 'file not found: ' + AFileName);
        Exit(False);
    end;

    try
        Text := TFile.ReadAllText(AFileName, TEncoding.UTF8);
    except
        on E: Exception do
        begin
            AddError(AErrors, 'cannot read file: ' + E.Message);
            Exit(False);
        end;
    end;

    Result := LoadFromJson(Text, APolicy, AErrors);
end;

class function TDenyPolicyService.LoadFromJson(const AJson: string;
    out APolicy: TDenyRuleSet; out AErrors: TArray<string>): Boolean;
var
    Data: TJSONValue;
    Root: TJSONObject;
    RulesValue: TJSONValue;
    RulesArray: TJSONArray;
    RuleValue: TJSONValue;
    RuleObj: TJSONObject;
    Rule: TGlobalTitleDenyRule;
    Policy: TDenyRuleSet;
    ParseErrors, ValidationErrors: TArray<string>;
    I: Integer;
begin
    APolicy := Default(TDenyRuleSet);
    SetLength(AErrors, 0);
    SetLength(ParseErrors, 0);
    SetLength(ValidationErrors, 0);

    Data := nil;
    try
        try
            Data := TJSONObject.ParseJSONValue(AJson);
        except
            on E: Exception do
                AddError(ParseErrors, 'invalid JSON: ' + E.Message);
        end;

        if Data = nil then
        begin
            if Length(ParseErrors) = 0 then
                AddError(ParseErrors, 'invalid JSON');
            AErrors := ParseErrors;
            Exit(False);
        end;

        if not (Data is TJSONObject) then
        begin
            AddError(ParseErrors, 'root must be a JSON object');
            AErrors := ParseErrors;
            Exit(False);
        end;

        Root := TJSONObject(Data);

        if not SameText(JsonString(Root, 'format'), DENY_SET_FORMAT) then
            AddError(ParseErrors, 'format must be "' + DENY_SET_FORMAT + '"');

        if JsonInt(Root, 'version', 0) <> DENY_SET_VERSION then
            AddError(ParseErrors,
                Format('unsupported version %d (expected %d)',
                [JsonInt(Root, 'version', 0), DENY_SET_VERSION]));

        Policy := Default(TDenyRuleSet);
        Policy.Name := JsonString(Root, 'name');

        RulesValue := Root.GetValue('rules');
        if not (RulesValue is TJSONArray) then
        begin
            AddError(ParseErrors, 'rules must be a JSON array');
            APolicy := Policy;
            AErrors := ParseErrors;
            Exit(False);
        end;

        RulesArray := TJSONArray(RulesValue);
        SetLength(Policy.Rules, RulesArray.Count);
        for I := 0 to RulesArray.Count - 1 do
        begin
            RuleValue := RulesArray.Items[I];
            if not (RuleValue is TJSONObject) then
            begin
                AddError(ParseErrors,
                    Format('rule %d must be a JSON object', [I + 1]));
                Continue;
            end;

            RuleObj := TJSONObject(RuleValue);
            Rule := Default(TGlobalTitleDenyRule);
            Rule.Name := JsonString(RuleObj, 'name');
            Rule.Pattern := JsonString(RuleObj, 'pattern');
            Rule.CaseSensitive := JsonBool(RuleObj, 'caseSensitive', False);
            Rule.Enabled := JsonBool(RuleObj, 'enabled', True);
            Policy.Rules[I] := Rule;
        end;

        if Validate(Policy, ValidationErrors) then
        begin
            APolicy := Policy;
            Result := Length(ParseErrors) = 0;
        end
        else
        begin
            APolicy := Policy;
            Result := False;
        end;

        AErrors := ParseErrors;
        for I := 0 to High(ValidationErrors) do
            AddError(AErrors, ValidationErrors[I]);
        if Length(ParseErrors) > 0 then
            Result := False;
    finally
        Data.Free;
    end;
end;

class function TDenyPolicyService.Validate(var APolicy: TDenyRuleSet;
    out AErrors: TArray<string>): Boolean;
var
    I, J: Integer;
    Rule: TGlobalTitleDenyRule;
    RegexError: string;
begin
    SetLength(AErrors, 0);

    APolicy.Name := Trim(APolicy.Name);
    if APolicy.Name = '' then
        AddError(AErrors, 'policy name is empty');

    for I := 0 to High(APolicy.Rules) do
    begin
        Rule := APolicy.Rules[I];
        Rule.Name := Trim(Rule.Name);
        Rule.Pattern := Trim(Rule.Pattern);

        if Rule.Pattern = '' then
            AddError(AErrors, Format('rule %d: pattern is empty', [I + 1]))
        else if not TRegexSafety.TryCompile(Rule.Pattern, RegexError) then
            AddError(AErrors, Format('rule %d "%s": invalid regex: %s',
                [I + 1, Rule.Name, RegexError]));

        if Rule.Name <> '' then
            for J := 0 to I - 1 do
                if SameText(APolicy.Rules[J].Name, Rule.Name) then
                begin
                    AddError(AErrors,
                        Format('duplicate rule name: %s', [Rule.Name]));
                    Break;
                end;

        APolicy.Rules[I] := Rule;
    end;

    Result := Length(AErrors) = 0;
end;

class function TDenyPolicyService.SaveToFile(const AFileName: string;
    const APolicy: TDenyRuleSet): Boolean;
begin
    try
        TFile.WriteAllText(AFileName, ToJson(APolicy), TEncoding.UTF8);
        Result := True;
    except
        Result := False;
    end;
end;

class function TDenyPolicyService.ToJson(const APolicy: TDenyRuleSet): string;
var
    Root: TJSONObject;
    RulesArray: TJSONArray;
    RuleObj: TJSONObject;
    Rule: TGlobalTitleDenyRule;
begin
    Root := TJSONObject.Create;
    try
        Root.AddPair('format', DENY_SET_FORMAT);
        Root.AddPair('version', TJSONNumber.Create(DENY_SET_VERSION));
        Root.AddPair('name', APolicy.Name);

        RulesArray := TJSONArray.Create;
        Root.AddPair('rules', RulesArray);
        for Rule in APolicy.Rules do
        begin
            RuleObj := TJSONObject.Create;
            RuleObj.AddPair('name', Rule.Name);
            RuleObj.AddPair('pattern', Rule.Pattern);
            RuleObj.AddPair('caseSensitive', TJSONBool.Create(Rule.CaseSensitive));
            RuleObj.AddPair('enabled', TJSONBool.Create(Rule.Enabled));
            RulesArray.AddElement(RuleObj);
        end;

        Result := Root.Format(2);
    finally
        Root.Free;
    end;
end;

class function TDenyPolicyService.TestTitle(const ATitle: string;
    const ARules: TArray<TGlobalTitleDenyRule>;
    out AMatches: TArray<TDenyPolicyMatch>): Boolean;
var
    Rule: TGlobalTitleDenyRule;
    Match: TDenyPolicyMatch;
    Options: TRegExOptions;
begin
    SetLength(AMatches, 0);
    Result := False;

    for Rule in ARules do
    begin
        if (not Rule.Enabled) or (Trim(Rule.Pattern) = '') then
            Continue;

        Options := [];
        if not Rule.CaseSensitive then
            Options := [roIgnoreCase];

        if not TRegexSafety.IsMatch(ATitle, Rule.Pattern, Options) then
            Continue;

        Match.Name := Rule.Name;
        Match.Pattern := Rule.Pattern;
        SetLength(AMatches, Length(AMatches) + 1);
        AMatches[High(AMatches)] := Match;
        Result := True;
    end;
end;

class procedure TDenyPolicyService.ApplyToSettings(var ASettings: TAppSettings;
    const APolicy: TDenyRuleSet);
var
    I, Index: Integer;
    DenySet: TDenyRuleSet;
begin
    DenySet := Default(TDenyRuleSet);
    DenySet.Name := APolicy.Name;
    DenySet.Rules := Copy(APolicy.Rules, 0, Length(APolicy.Rules));

    Index := -1;
    for I := 0 to High(ASettings.DenyRuleSets) do
        if SameText(ASettings.DenyRuleSets[I].Name, DenySet.Name) then
        begin
            Index := I;
            Break;
        end;

    if Index < 0 then
    begin
        SetLength(ASettings.DenyRuleSets, Length(ASettings.DenyRuleSets) + 1);
        Index := High(ASettings.DenyRuleSets);
    end;
    ASettings.DenyRuleSets[Index] := DenySet;

    ASettings.ActiveDenyRuleSet := DenySet.Name;
    ASettings.GlobalTitleDenyRules.Items :=
        Copy(DenySet.Rules, 0, Length(DenySet.Rules));
end;

class function TDenyPolicyService.CheckToJson(const AFileName: string;
    const APolicy: TDenyRuleSet; const ATitle: string;
    const AErrors: TArray<string>): string;
var
    Root: TJSONObject;
    Matches: TArray<TDenyPolicyMatch>;
    RulesArray: TJSONArray;
    RuleObj: TJSONObject;
    ErrorsArray: TJSONArray;
    Match: TDenyPolicyMatch;
    ErrorText: string;
    Blocked: Boolean;
begin
    Blocked := (Length(AErrors) = 0) and TestTitle(ATitle, APolicy.Rules, Matches);

    Root := TJSONObject.Create;
    try
        Root.AddPair('format', DENY_CHECK_FORMAT);
        Root.AddPair('version', TJSONNumber.Create(DENY_CHECK_VERSION));
        Root.AddPair('file', AFileName);
        Root.AddPair('name', APolicy.Name);
        Root.AddPair('title', ATitle);
        Root.AddPair('blocked', TJSONBool.Create(Blocked));

        RulesArray := TJSONArray.Create;
        Root.AddPair('matchedRules', RulesArray);
        if Blocked then
            for Match in Matches do
            begin
                RuleObj := TJSONObject.Create;
                RuleObj.AddPair('name', Match.Name);
                RuleObj.AddPair('pattern', Match.Pattern);
                RulesArray.AddElement(RuleObj);
            end;

        ErrorsArray := TJSONArray.Create;
        Root.AddPair('errors', ErrorsArray);
        for ErrorText in AErrors do
            ErrorsArray.Add(ErrorText);

        Result := Root.ToJSON;
    finally
        Root.Free;
    end;
end;

end.
