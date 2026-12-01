unit Tests.ConsoleCommands;

interface

uses
    DUnitX.TestFramework,
    Common.CmdLine,
    Core.Entities.Snippet,
    Data.Database.Migrations,
    MacroInputTypes,
    System.JSON,
    System.SysUtils
    ;

type
    [TestFixture]
    TConsoleCommandsTests = class(TObject)
    private
        function MakeCheck(const AName: string; AStatus: TDoctorStatus): TDoctorCheck;
    public
        [Test]
        procedure DoctorExitCode_AllOk;
        [Test]
        procedure DoctorExitCode_Warning;
        [Test]
        procedure DoctorExitCode_CommonFailure;
        [Test]
        procedure DoctorExitCode_IntegrityFailure;
        [Test]
        procedure DoctorExitCode_MissingDbFile;
        [Test]
        procedure DoctorJson_ContainsEveryField;
        [Test]
        procedure DoctorChecks_WithoutDbPath_Works;
        [Test]
        procedure SnippetsJson_ListWithoutContent;
        [Test]
        procedure SnippetsJson_SearchWithContent;
        [Test]
        procedure SnippetsJson_EmptyArray;
        [Test]
        procedure RunDryRunJson_HasContractFields;
        [Test]
        procedure RunDryRunJson_RedactsPasswordInputs;
        [Test]
        procedure RunDryRunJson_CollectsWarnings;
        [Test]
        procedure ExportAudit_ValidatesFiltersAndMissingDatabase;
    end;

implementation

procedure TConsoleCommandsTests.ExportAudit_ValidatesFiltersAndMissingDatabase;
var
    Params: TCmdLineParams;
begin
    Params := TCmdLineParams.ParseFrom(['-export-audit=audit.json',
        '-from=100', '-to=200', '-host=test', '-status=blocked']);
    Assert.IsTrue(Params.HasConsoleCommand);
    Assert.AreEqual<Int64>(100, Params.AuditFrom);
    Assert.AreEqual<Int64>(200, Params.AuditTo);
    Assert.AreEqual('test', Params.AuditHost);
    Assert.AreEqual('blocked', Params.AuditStatus);
    Assert.AreEqual(4, ExecuteMaintenanceCommand(Params));
    Assert.AreEqual(3, ExecuteMaintenanceCommand(TCmdLineParams.ParseFrom(
        ['-export-audit=audit.json', '-from=invalid'])));
    Assert.AreEqual(3, ExecuteMaintenanceCommand(TCmdLineParams.ParseFrom(
        ['-export-audit=audit.json', '-status=invalid'])));
    Assert.AreEqual(3, ExecuteMaintenanceCommand(TCmdLineParams.ParseFrom(
        ['-export-audit=audit.json', '-from=200', '-to=100'])));
end;

function TConsoleCommandsTests.MakeCheck(const AName: string;
    AStatus: TDoctorStatus): TDoctorCheck;
begin
    Result := Default(TDoctorCheck);
    Result.Name := AName;
    Result.Status := AStatus;
    Result.Detail := 'detail';
    Result.Fix := 'fix';
end;

function MakeTranscriptLine(AKind: TTranscriptKind; const AMacro, AName,
    ADetail: string; AInputType: TMacroInputType;
    const AWarning: string): TTranscriptLine;
begin
    Result := Default(TTranscriptLine);
    Result.Kind := AKind;
    Result.Macro := AMacro;
    Result.Name := AName;
    Result.Detail := ADetail;
    Result.InputType := AInputType;
    Result.Warning := AWarning;
end;

procedure TConsoleCommandsTests.DoctorExitCode_AllOk;
var
    Checks: TArray<TDoctorCheck>;
begin
    Checks := [MakeCheck('app-version', dsOk), MakeCheck('ai', dsInfo)];
    Assert.AreEqual(0, DoctorExitCode(Checks));
end;

procedure TConsoleCommandsTests.DoctorExitCode_Warning;
var
    Checks: TArray<TDoctorCheck>;
begin
    Checks := [MakeCheck('app-version', dsInfo), MakeCheck('engine-dll', dsWarn)];
    Assert.AreEqual(DOCTOR_EXIT_WARN, DoctorExitCode(Checks));
end;

procedure TConsoleCommandsTests.DoctorExitCode_CommonFailure;
var
    Checks: TArray<TDoctorCheck>;
begin
    Checks := [MakeCheck('settings', dsFail)];
    Assert.AreEqual(3, DoctorExitCode(Checks));
end;

procedure TConsoleCommandsTests.DoctorExitCode_IntegrityFailure;
var
    Checks: TArray<TDoctorCheck>;
begin
    Checks := [MakeCheck('settings', dsWarn), MakeCheck('db-integrity', dsFail)];
    Assert.AreEqual(5, DoctorExitCode(Checks));
end;

procedure TConsoleCommandsTests.DoctorExitCode_MissingDbFile;
var
    Checks: TArray<TDoctorCheck>;
begin
    Checks := [MakeCheck('db-file', dsFail)];
    Assert.AreEqual(4, DoctorExitCode(Checks));
end;

procedure TConsoleCommandsTests.DoctorJson_ContainsEveryField;
var
    Checks: TArray<TDoctorCheck>;
    Json: string;
begin
    Checks := [MakeCheck('settings', dsWarn)];
    Json := DoctorChecksToJson(Checks);

    Assert.IsTrue(Json.Contains('"name":"settings"'));
    Assert.IsTrue(Json.Contains('"status":"warning"'));
    Assert.IsTrue(Json.Contains('"detail":"detail"'));
    Assert.IsTrue(Json.Contains('"fix":"fix"'));
end;

procedure TConsoleCommandsTests.DoctorChecks_WithoutDbPath_Works;
var
    Params: TCmdLineParams;
    Checks: TArray<TDoctorCheck>;
    I: Integer;
begin
    Params := Default(TCmdLineParams);
    Checks := BuildDoctorChecks(Params);

    Assert.IsTrue(Length(Checks) >= 6);
    for I := 0 to High(Checks) do
        Assert.IsFalse(Checks[I].Name = 'db-file');
end;

function MakeSnippet(AID: Integer; const ATitle: string): TSnippetDTO;
begin
    Result := Default(TSnippetDTO);
    Result.ID := AID;
    Result.Title := ATitle;
    Result.Language := 'bash';
    Result.CategoryID := 3;
    Result.Content := 'echo test';
    Result.Comment := 'a comment';
    SetLength(Result.Tags, 1);
    Result.Tags[0].Name := 'deploy';
end;

procedure TConsoleCommandsTests.SnippetsJson_ListWithoutContent;
var
    Snippets: TArray<TSnippetDTO>;
    Json: string;
    Data: TJSONValue;
    Arr: TJSONArray;
    Obj: TJSONObject;
begin
    Snippets := [MakeSnippet(7, 'deploy script')];
    Json := SnippetsToJson(Snippets, False);
    Data := TJSONObject.ParseJSONValue(Json);
    try
        Assert.IsNotNull(Data);
        Assert.IsTrue(Data is TJSONArray);
        Arr := Data as TJSONArray;
        Assert.AreEqual(1, Arr.Count);
        Obj := Arr.Items[0] as TJSONObject;
        Assert.AreEqual(7, Obj.GetValue<Integer>('id'));
        Assert.AreEqual('deploy script', Obj.GetValue<string>('title'));
        Assert.AreEqual('bash', Obj.GetValue<string>('language'));
        Assert.AreEqual('deploy', (Obj.GetValue('tags') as TJSONArray).Items[0].Value);
        Assert.IsNull(Obj.GetValue('content'));
    finally
        Data.Free;
    end;
end;

procedure TConsoleCommandsTests.SnippetsJson_SearchWithContent;
var
    Snippets: TArray<TSnippetDTO>;
    Json: string;
    Data: TJSONValue;
    Obj: TJSONObject;
begin
    Snippets := [MakeSnippet(9, 'search hit')];
    Json := SnippetsToJson(Snippets, True);
    Data := TJSONObject.ParseJSONValue(Json);
    try
        Obj := (Data as TJSONArray).Items[0] as TJSONObject;
        Assert.AreEqual('echo test', Obj.GetValue<string>('content'));
        Assert.AreEqual('a comment', Obj.GetValue<string>('comment'));
    finally
        Data.Free;
    end;
end;

procedure TConsoleCommandsTests.SnippetsJson_EmptyArray;
var
    Snippets: TArray<TSnippetDTO>;
begin
    Snippets := nil;
    Assert.AreEqual('[]', SnippetsToJson(Snippets, False));
end;

procedure TConsoleCommandsTests.RunDryRunJson_HasContractFields;
var
    Json: string;
    Data: TJSONValue;
    Root, SnippetObj, StepObj, PolicyObj: TJSONObject;
    TranscriptArr, RulesArr, WarningsArr, ErrorsArr: TJSONArray;
begin
    Json := RunDryRunToJson(MakeSnippet(42, 'preview'),
        [MakeTranscriptLine(tlText, 'kubectl get pods', '', 'kubectl get pods',
            mitString, '')], []);
    Data := TJSONObject.ParseJSONValue(Json);
    try
        Assert.IsNotNull(Data);
        Root := Data as TJSONObject;
        Assert.AreEqual('ssk-run-dry-run', Root.GetValue<string>('format'));
        Assert.AreEqual(1, Root.GetValue<Integer>('version'));
        Assert.AreEqual('SSHSnippetsKeeper', Root.GetValue<string>('generator'));
        Assert.IsTrue(Root.GetValue<Boolean>('dryRun'));

        SnippetObj := Root.GetValue('snippet') as TJSONObject;
        Assert.AreEqual(42, SnippetObj.GetValue<Integer>('id'));
        Assert.AreEqual('preview', SnippetObj.GetValue<string>('title'));
        Assert.AreEqual(3, SnippetObj.GetValue<Integer>('categoryId'));
        Assert.AreEqual('bash', SnippetObj.GetValue<string>('language'));
        Assert.IsNull(SnippetObj.GetValue('content'));

        TranscriptArr := Root.GetValue('transcript') as TJSONArray;
        Assert.AreEqual(1, TranscriptArr.Count);
        StepObj := TranscriptArr.Items[0] as TJSONObject;
        Assert.AreEqual('text', StepObj.GetValue<string>('kind'));
        Assert.AreEqual('kubectl get pods', StepObj.GetValue<string>('macro'));
        Assert.AreEqual('', StepObj.GetValue<string>('name'));
        Assert.AreEqual('kubectl get pods', StepObj.GetValue<string>('detail'));
        Assert.AreEqual('string', StepObj.GetValue<string>('inputType'));
        Assert.AreEqual('', StepObj.GetValue<string>('warning'));

        PolicyObj := Root.GetValue('targetPolicy') as TJSONObject;
        Assert.AreEqual('unknown', PolicyObj.GetValue<string>('decision'));
        Assert.AreEqual('', PolicyObj.GetValue<string>('reason'));
        RulesArr := PolicyObj.GetValue('matchedRules') as TJSONArray;
        Assert.AreEqual(0, RulesArr.Count);

        WarningsArr := Root.GetValue('warnings') as TJSONArray;
        ErrorsArr := Root.GetValue('errors') as TJSONArray;
        Assert.AreEqual(0, WarningsArr.Count);
        Assert.AreEqual(0, ErrorsArr.Count);
    finally
        Data.Free;
    end;
end;

procedure TConsoleCommandsTests.RunDryRunJson_RedactsPasswordInputs;
var
    Json: string;
    Data: TJSONValue;
    StepObj: TJSONObject;
    TranscriptArr: TJSONArray;
begin
    Json := RunDryRunToJson(MakeSnippet(7, 'password demo'),
        [MakeTranscriptLine(tlInput, '{INPUT[PASSWORD:hunter2]:Пароль}',
            'Пароль', 'hunter2', mitPassword, '')], []);
    Assert.IsFalse(Json.Contains('hunter2'));

    Data := TJSONObject.ParseJSONValue(Json);
    try
        TranscriptArr := (Data as TJSONObject).GetValue('transcript') as TJSONArray;
        StepObj := TranscriptArr.Items[0] as TJSONObject;
        Assert.AreEqual('input', StepObj.GetValue<string>('kind'));
        Assert.AreEqual('password', StepObj.GetValue<string>('inputType'));
        Assert.AreEqual('[redacted]', StepObj.GetValue<string>('macro'));
        Assert.AreEqual('[redacted]', StepObj.GetValue<string>('detail'));
        Assert.AreEqual('Пароль', StepObj.GetValue<string>('name'));
    finally
        Data.Free;
    end;
end;

procedure TConsoleCommandsTests.RunDryRunJson_CollectsWarnings;
var
    Json: string;
    Data: TJSONValue;
    WarningsArr: TJSONArray;
    First, Second: TJSONObject;
begin
    Json := RunDryRunToJson(MakeSnippet(8, 'warnings'),
        [MakeTranscriptLine(tlWarning, '{BAR}', '', '', mitString,
            DRY_RUN_WARN_UNKNOWN)], ['{FOO}']);
    Data := TJSONObject.ParseJSONValue(Json);
    try
        WarningsArr := (Data as TJSONObject).GetValue('warnings') as TJSONArray;
        Assert.AreEqual(2, WarningsArr.Count);
        First := WarningsArr.Items[0] as TJSONObject;
        Second := WarningsArr.Items[1] as TJSONObject;
        Assert.AreEqual(DRY_RUN_WARN_UNKNOWN, First.GetValue<string>('code'));
        Assert.AreEqual('{BAR}', First.GetValue<string>('macro'));
        Assert.AreEqual(DRY_RUN_WARN_UNKNOWN, Second.GetValue<string>('code'));
        Assert.AreEqual('{FOO}', Second.GetValue<string>('macro'));
    finally
        Data.Free;
    end;
end;

end.
