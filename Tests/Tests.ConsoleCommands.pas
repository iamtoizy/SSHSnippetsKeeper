unit Tests.ConsoleCommands;

interface

uses
    DUnitX.TestFramework,
    Common.CmdLine,
    Core.Entities.Snippet,
    Data.Database.Migrations,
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
    end;

implementation

function TConsoleCommandsTests.MakeCheck(const AName: string;
    AStatus: TDoctorStatus): TDoctorCheck;
begin
    Result := Default(TDoctorCheck);
    Result.Name := AName;
    Result.Status := AStatus;
    Result.Detail := 'detail';
    Result.Fix := 'fix';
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

end.
