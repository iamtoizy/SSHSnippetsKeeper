unit Tests.DenyPolicyService;

interface

uses
    DUnitX.TestFramework,
    Core.Interfaces.Settings,
    DenyPolicyService,
    System.SysUtils
    ;

type
    [TestFixture]
    TDenyPolicyServiceTests = class(TObject)
    private
        FDir: string;
        function TempFile(const AName: string): string;
        function MakeRule(const AName, APattern: string;
            ACaseSensitive: Boolean = False;
            AEnabled: Boolean = True): TGlobalTitleDenyRule;
        function MakePolicy(const AName: string;
            const ARules: TArray<TGlobalTitleDenyRule>): TDenyRuleSet;
        function ErrorsToText(const AErrors: TArray<string>): string;
    public
        [Setup]
        procedure Setup;
        [TearDown]
        procedure TearDown;

        [Test]
        procedure SaveLoad_Roundtrip_PreservesRules;
        [Test]
        procedure Load_LegacyJson_DefaultsCaseAndEnabled;
        [Test]
        procedure Load_InvalidJson_ReportsError;
        [Test]
        procedure LoadFromFile_MissingFile_ReportsError;
        [Test]
        procedure Validate_TrimsWhitespace;
        [Test]
        procedure Validate_EmptyPolicyName_ReportsError;
        [Test]
        procedure Validate_EmptyPattern_ReportsError;
        [Test]
        procedure Validate_InvalidRegex_ReportsError;
        [Test]
        procedure Validate_DuplicateNamesCaseInsensitive_ReportsError;
        [Test]
        procedure TestTitle_CaseInsensitiveByDefault_BlocksProd;
        [Test]
        procedure TestTitle_CaseSensitive_DoesNotMatchWrongCase;
        [Test]
        procedure TestTitle_CaseSensitive_MatchesExactCase;
        [Test]
        procedure TestTitle_DisabledRuleIgnored;
        [Test]
        procedure TestTitle_EmptySet_NotBlocked;
        [Test]
        procedure CheckToJson_HasContractFields;
        [Test]
        procedure CheckToJson_ErrorsKeepBlockedFalse;
        [Test]
        procedure ApplyToSettings_UpsertsByName_AndActivates;
    end;

implementation

uses
    System.IOUtils,
    System.JSON
    ;

function TDenyPolicyServiceTests.TempFile(const AName: string): string;
begin
    Result := TPath.Combine(FDir, AName);
end;

function TDenyPolicyServiceTests.MakeRule(const AName, APattern: string;
    ACaseSensitive: Boolean; AEnabled: Boolean): TGlobalTitleDenyRule;
begin
    Result := Default(TGlobalTitleDenyRule);
    Result.Name := AName;
    Result.Pattern := APattern;
    Result.CaseSensitive := ACaseSensitive;
    Result.Enabled := AEnabled;
end;

function TDenyPolicyServiceTests.MakePolicy(const AName: string;
    const ARules: TArray<TGlobalTitleDenyRule>): TDenyRuleSet;
begin
    Result := Default(TDenyRuleSet);
    Result.Name := AName;
    Result.Rules := ARules;
end;

function TDenyPolicyServiceTests.ErrorsToText(
    const AErrors: TArray<string>): string;
var
    I: Integer;
begin
    Result := '';
    for I := 0 to High(AErrors) do
    begin
        if Result <> '' then
            Result := Result + '; ';
        Result := Result + AErrors[I];
    end;
end;

procedure TDenyPolicyServiceTests.Setup;
begin
    FDir := TPath.Combine(TPath.GetTempPath,
        'ssk-deny-' + TGuid.NewGuid.ToString);
    TDirectory.CreateDirectory(FDir);
end;

procedure TDenyPolicyServiceTests.TearDown;
begin
    if TDirectory.Exists(FDir) then
        TDirectory.Delete(FDir, True);
end;

procedure TDenyPolicyServiceTests.SaveLoad_Roundtrip_PreservesRules;
var
    Policy, Loaded: TDenyRuleSet;
    Errors: TArray<string>;
    FileName: string;
begin
    Policy := MakePolicy('prod-safe', [
        MakeRule('Prod DB', '.*prod.*db.*', False, True),
        MakeRule('', '^legacy$', True, False)
    ]);
    FileName := TempFile('deny-set.json');

    Assert.IsTrue(TDenyPolicyService.SaveToFile(FileName, Policy),
        'SaveToFile failed');
    Assert.IsTrue(TDenyPolicyService.LoadFromFile(FileName, Loaded, Errors),
        ErrorsToText(Errors));

    Assert.AreEqual('prod-safe', Loaded.Name);
    Assert.AreEqual(2, Integer(Length(Loaded.Rules)));
    Assert.AreEqual('Prod DB', Loaded.Rules[0].Name);
    Assert.AreEqual('.*prod.*db.*', Loaded.Rules[0].Pattern);
    Assert.IsFalse(Loaded.Rules[0].CaseSensitive);
    Assert.IsTrue(Loaded.Rules[0].Enabled);
    Assert.AreEqual('', Loaded.Rules[1].Name);
    Assert.IsTrue(Loaded.Rules[1].CaseSensitive);
    Assert.IsFalse(Loaded.Rules[1].Enabled);
end;

procedure TDenyPolicyServiceTests.Load_LegacyJson_DefaultsCaseAndEnabled;
var
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
begin
    Assert.IsTrue(TDenyPolicyService.LoadFromJson(
        '{"format":"ssk-deny-set","version":1,"name":"legacy",' +
        '"rules":[{"name":"Prod","pattern":"prod"}]}', Policy, Errors),
        ErrorsToText(Errors));

    Assert.AreEqual(1, Integer(Length(Policy.Rules)));
    Assert.IsFalse(Policy.Rules[0].CaseSensitive);
    Assert.IsTrue(Policy.Rules[0].Enabled);
end;

procedure TDenyPolicyServiceTests.Load_InvalidJson_ReportsError;
var
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
begin
    Assert.IsFalse(TDenyPolicyService.LoadFromJson('{not json', Policy, Errors));
    Assert.IsTrue(Length(Errors) > 0);
end;

procedure TDenyPolicyServiceTests.LoadFromFile_MissingFile_ReportsError;
var
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
begin
    Assert.IsFalse(TDenyPolicyService.LoadFromFile(
        TempFile('missing.json'), Policy, Errors));
    Assert.IsTrue(ErrorsToText(Errors).Contains('file not found'));
end;

procedure TDenyPolicyServiceTests.Validate_TrimsWhitespace;
var
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
begin
    Policy := MakePolicy('  prod-safe  ', [
        MakeRule('  Prod DB  ', '  .*prod.*db.*  ')
    ]);

    Assert.IsTrue(TDenyPolicyService.Validate(Policy, Errors),
        ErrorsToText(Errors));
    Assert.AreEqual('prod-safe', Policy.Name);
    Assert.AreEqual('Prod DB', Policy.Rules[0].Name);
    Assert.AreEqual('.*prod.*db.*', Policy.Rules[0].Pattern);
end;

procedure TDenyPolicyServiceTests.Validate_EmptyPolicyName_ReportsError;
var
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
begin
    Policy := MakePolicy('   ', [MakeRule('Prod', 'prod')]);
    Assert.IsFalse(TDenyPolicyService.Validate(Policy, Errors));
    Assert.IsTrue(ErrorsToText(Errors).Contains('policy name is empty'));
end;

procedure TDenyPolicyServiceTests.Validate_EmptyPattern_ReportsError;
var
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
begin
    Policy := MakePolicy('prod-safe', [MakeRule('Prod', '   ')]);
    Assert.IsFalse(TDenyPolicyService.Validate(Policy, Errors));
    Assert.IsTrue(ErrorsToText(Errors).Contains('pattern is empty'));
end;

procedure TDenyPolicyServiceTests.Validate_InvalidRegex_ReportsError;
var
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
begin
    Policy := MakePolicy('prod-safe', [MakeRule('Bad', '[')]);
    Assert.IsFalse(TDenyPolicyService.Validate(Policy, Errors));
    Assert.IsTrue(ErrorsToText(Errors).Contains('invalid regex'));
end;

procedure TDenyPolicyServiceTests.Validate_DuplicateNamesCaseInsensitive_ReportsError;
var
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
begin
    Policy := MakePolicy('prod-safe', [
        MakeRule('Prod', 'prod'),
        MakeRule('prod', 'prod-2')
    ]);
    Assert.IsFalse(TDenyPolicyService.Validate(Policy, Errors));
    Assert.IsTrue(ErrorsToText(Errors).Contains('duplicate rule name'));
end;

procedure TDenyPolicyServiceTests.TestTitle_CaseInsensitiveByDefault_BlocksProd;
var
    Matches: TArray<TDenyPolicyMatch>;
begin
    Assert.IsTrue(TDenyPolicyService.TestTitle('Prod DB - MobaXterm',
        [MakeRule('Prod DB', '.*prod.*db.*')], Matches));
    Assert.AreEqual(1, Integer(Length(Matches)));
    Assert.AreEqual('Prod DB', Matches[0].Name);
    Assert.AreEqual('.*prod.*db.*', Matches[0].Pattern);
end;

procedure TDenyPolicyServiceTests.TestTitle_CaseSensitive_DoesNotMatchWrongCase;
var
    Matches: TArray<TDenyPolicyMatch>;
begin
    Assert.IsFalse(TDenyPolicyService.TestTitle('Prod DB - MobaXterm',
        [MakeRule('Prod DB', 'prod db', True)], Matches));
    Assert.AreEqual(0, Integer(Length(Matches)));
end;

procedure TDenyPolicyServiceTests.TestTitle_CaseSensitive_MatchesExactCase;
var
    Matches: TArray<TDenyPolicyMatch>;
begin
    Assert.IsTrue(TDenyPolicyService.TestTitle('prod db - MobaXterm',
        [MakeRule('Prod DB', 'prod db', True)], Matches));
    Assert.AreEqual(1, Integer(Length(Matches)));
end;

procedure TDenyPolicyServiceTests.TestTitle_DisabledRuleIgnored;
var
    Matches: TArray<TDenyPolicyMatch>;
begin
    Assert.IsFalse(TDenyPolicyService.TestTitle('Prod DB',
        [MakeRule('Prod DB', '.*prod.*', False, False)], Matches));
    Assert.AreEqual(0, Integer(Length(Matches)));
end;

procedure TDenyPolicyServiceTests.TestTitle_EmptySet_NotBlocked;
var
    Matches: TArray<TDenyPolicyMatch>;
begin
    Assert.IsFalse(TDenyPolicyService.TestTitle('Prod DB', [], Matches));
    Assert.AreEqual(0, Integer(Length(Matches)));
end;

procedure TDenyPolicyServiceTests.CheckToJson_HasContractFields;
var
    Policy: TDenyRuleSet;
    Json: string;
    Data: TJSONValue;
    Root, RuleObj: TJSONObject;
    Matches: TJSONArray;
    Errors: TJSONArray;
begin
    Policy := MakePolicy('prod-safe', [MakeRule('Prod DB', '.*prod.*db.*')]);
    Json := TDenyPolicyService.CheckToJson('C:\policies\deny-set.json',
        Policy, 'Prod DB - MobaXterm', []);
    Data := TJSONObject.ParseJSONValue(Json);
    try
        Assert.IsNotNull(Data);
        Root := Data as TJSONObject;
        Assert.AreEqual('ssk-deny-check', Root.GetValue<string>('format'));
        Assert.AreEqual(1, Root.GetValue<Integer>('version'));
        Assert.AreEqual('C:\policies\deny-set.json',
            Root.GetValue<string>('file'));
        Assert.AreEqual('prod-safe', Root.GetValue<string>('name'));
        Assert.AreEqual('Prod DB - MobaXterm',
            Root.GetValue<string>('title'));
        Assert.IsTrue(Root.GetValue<Boolean>('blocked'));

        Matches := Root.GetValue('matchedRules') as TJSONArray;
        Assert.AreEqual(1, Matches.Count);
        RuleObj := Matches.Items[0] as TJSONObject;
        Assert.AreEqual('Prod DB', RuleObj.GetValue<string>('name'));
        Assert.AreEqual('.*prod.*db.*', RuleObj.GetValue<string>('pattern'));

        Errors := Root.GetValue('errors') as TJSONArray;
        Assert.AreEqual(0, Errors.Count);
    finally
        Data.Free;
    end;
end;

procedure TDenyPolicyServiceTests.CheckToJson_ErrorsKeepBlockedFalse;
var
    Policy: TDenyRuleSet;
    Json: string;
    Data: TJSONValue;
    Root: TJSONObject;
    Errors: TJSONArray;
begin
    Policy := MakePolicy('prod-safe', [MakeRule('Prod DB', '.*prod.*db.*')]);
    Json := TDenyPolicyService.CheckToJson('deny-set.json', Policy,
        'Prod DB', ['invalid regex']);
    Data := TJSONObject.ParseJSONValue(Json);
    try
        Root := Data as TJSONObject;
        Assert.IsFalse(Root.GetValue<Boolean>('blocked'));
        Errors := Root.GetValue('errors') as TJSONArray;
        Assert.AreEqual(1, Errors.Count);
        Assert.AreEqual('invalid regex', Errors.Items[0].Value);
    finally
        Data.Free;
    end;
end;

procedure TDenyPolicyServiceTests.ApplyToSettings_UpsertsByName_AndActivates;
var
    Settings: TAppSettings;
    Policy: TDenyRuleSet;
begin
    Settings := Default(TAppSettings);
    SetLength(Settings.DenyRuleSets, 2);
    Settings.DenyRuleSets[0] := MakePolicy('other',
        [MakeRule('Other', 'other')]);
    Settings.DenyRuleSets[1] := MakePolicy('prod-safe',
        [MakeRule('Old', 'old')]);
    Settings.ActiveDenyRuleSet := 'other';

    Policy := MakePolicy('prod-safe', [MakeRule('Prod DB', '.*prod.*db.*')]);
    TDenyPolicyService.ApplyToSettings(Settings, Policy);

    Assert.AreEqual(2, Integer(Length(Settings.DenyRuleSets)));
    Assert.AreEqual('other', Settings.DenyRuleSets[0].Name);
    Assert.AreEqual(1, Integer(Length(Settings.DenyRuleSets[1].Rules)));
    Assert.AreEqual('Prod DB', Settings.DenyRuleSets[1].Rules[0].Name);
    Assert.AreEqual('prod-safe', Settings.ActiveDenyRuleSet);
    Assert.AreEqual(1, Integer(Length(Settings.GlobalTitleDenyRules.Items)));
    Assert.AreEqual('Prod DB',
        Settings.GlobalTitleDenyRules.Items[0].Name);
end;

end.
