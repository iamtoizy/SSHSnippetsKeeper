unit Tests.SnippetHeaders;

interface

uses
    DUnitX.TestFramework,
    FireDAC.Comp.Client,
    MacroCounters,
    System.Generics.Collections,
    Core.Interfaces.Services
    ;

type
    [TestFixture]
    TSnippetHeadersTests = class(TObject)
    private
        FConn: TFDConnection;
        function SchemaPath(const Filename: string): string;
        procedure ExecScript(const Filenames: array of string);
        function AddCategoryRaw(const Name: string; UserID: Integer = 1): Integer;
        function MakeService: ISnippetService;
        function SnapshotHasID(const Entries: TArray<TCounterEntry>; ID: Integer): Boolean;
    public
        [Setup]
        procedure Setup;
        [TearDown]
        procedure TearDown;
        [Test]
        procedure Batch_ReturnsTitleCategoryAndUser;
        [Test]
        procedure Batch_EmptyInput_ReturnsNil;
        [Test]
        procedure Batch_Contents_ReturnsSnippetText;
        [Test]
        procedure UpdateSnippet_RemovesCounterWhenMacroGone;
        [Test]
        procedure DeleteSnippet_RemovesCounter;
    end;

    [TestFixture]
    TCounterRowsTests = class(TObject)
    public
        [Test]
        procedure Rows_UseTitleAndKeepValue;
        [Test]
        procedure Rows_MissingHeader_GetsFallbackFlag;
        [Test]
        procedure Rows_NilHeaders_AllMissing;
        [Test]
        procedure Rows_ValidOnly_FiltersDeletedAndNoCounter;
        [Test]
        procedure CounterMacro_RecognizedOnlyAsMacro;
    end;

implementation

uses
    Core.Entities.Snippet,
    MacroEngine,
    UI.CounterRows,
    System.SysUtils,
    System.IOUtils,
    SnippetService,
    SnippetRepository,
    CategoryRepository,
    TagRepository,
    UserRepository,
    FireDAC.Comp.Script,
    FireDAC.Comp.ScriptCommands,
    FireDAC.Phys.SQLite,
    FireDAC.Phys.SQLiteWrapper.Stat,
    FireDAC.Stan.Def,
    FireDAC.Stan.Async,
    FireDAC.Stan.ExprFuncs
    ;

{ TSnippetHeadersTests }

function TSnippetHeadersTests.SchemaPath(const Filename: string): string;
var
    Dir: string;
begin
    Dir := TPath.GetDirectoryName(ParamStr(0));
    repeat
        Result := TPath.Combine(Dir, TPath.Combine('Database', TPath.Combine('Schema', Filename)));
        if TFile.Exists(Result) then
            Exit;
        Dir := TPath.GetDirectoryName(Dir);
    until Dir = '';
    raise Exception.Create('Schema file not found: ' + Result);
end;

procedure TSnippetHeadersTests.ExecScript(const Filenames: array of string);
var
    Script: TFDScript;
    SQL, Path: string;
    I: Integer;
begin
    SQL := '';
    for I := Low(Filenames) to High(Filenames) do
    begin
        Path := SchemaPath(Filenames[I]);
        if SQL <> '' then
            SQL := SQL + sLineBreak;
        SQL := SQL + TFile.ReadAllText(Path, TEncoding.UTF8);
    end;
    Script := TFDScript.Create(nil);
    try
        Script.Connection := FConn;
        Script.SQLScripts.Add.SQL.Text := SQL;
        Script.ExecuteAll;
    finally
        Script.Free;
    end;
end;

procedure TSnippetHeadersTests.Setup;
begin
    Counters.ResetAll;
    FConn := TFDConnection.Create(nil);
    FConn.Params.Add('DriverID=SQLite');
    FConn.Params.Add('Database=:memory:');
    FConn.Connected := True;
    FConn.ExecSQL('PRAGMA foreign_keys = ON');
    ExecScript(['000_schema_init.sql']);
    FConn.ExecSQL('INSERT OR IGNORE INTO users (id, name) VALUES (1, ''Local User'')');
end;

procedure TSnippetHeadersTests.TearDown;
begin
    FreeAndNil(FConn);
    Counters.ResetAll;
end;

function TSnippetHeadersTests.AddCategoryRaw(const Name: string; UserID: Integer): Integer;
begin
    FConn.ExecSQL('INSERT INTO snippet_categories (user_id, name, parent_id, sort_order) VALUES (?, ?, NULL, 0)',
        [UserID, Name]);
    Result := FConn.ExecSQLScalar('SELECT last_insert_rowid()');
end;

function TSnippetHeadersTests.MakeService: ISnippetService;
begin
    Result := TSnippetService.Create(
        TSnippetRepository.Create(FConn),
        TCategoryRepository.Create(FConn),
        TTagRepository.Create(FConn),
        TUserRepository.Create(FConn));
end;

function TSnippetHeadersTests.SnapshotHasID(const Entries: TArray<TCounterEntry>;
    ID: Integer): Boolean;
var
    Entry: TCounterEntry;
begin
    for Entry in Entries do
        if Entry.SnippetID = ID then
            Exit(True);
    Result := False;
end;

procedure TSnippetHeadersTests.Batch_ReturnsTitleCategoryAndUser;
var
    Svc: ISnippetService;
    Snip: TSnippetDTO;
    CatID, SnipID: Integer;
    Map: TDictionary<Integer, TSnippetHeaderDTO>;
    Header: TSnippetHeaderDTO;
begin
    CatID := AddCategoryRaw('w');
    Svc := MakeService;

    Snip := Default(TSnippetDTO);
    Snip.UserID := 1;
    Snip.Title := 'hn';
    Snip.Content := 'echo hi';
    Snip.CategoryID := CatID;
    SnipID := Svc.CreateSnippet(Snip, []);

    Map := Svc.GetSnippetHeadersByIDs([SnipID, 999999]);
    try
        Assert.IsNotNull(Map);
        Assert.IsTrue(Map.Count = 1);
        Assert.IsTrue(Map.TryGetValue(SnipID, Header));
        Assert.AreEqual(SnipID, Header.ID);
        Assert.AreEqual('hn', Header.Title);
        Assert.AreEqual(CatID, Header.CategoryID);
        Assert.AreEqual(1, Header.UserID);
        Assert.IsFalse(Map.ContainsKey(999999));
    finally
        Map.Free;
    end;
end;

procedure TSnippetHeadersTests.Batch_EmptyInput_ReturnsNil;
var
    Svc: ISnippetService;
    Map: TDictionary<Integer, TSnippetHeaderDTO>;
begin
    Svc := MakeService;
    Map := Svc.GetSnippetHeadersByIDs([]);
    try
        Assert.IsFalse(Assigned(Map));
    finally
        Map.Free;
    end;
end;

procedure TSnippetHeadersTests.Batch_Contents_ReturnsSnippetText;
var
    Svc: ISnippetService;
    Snip: TSnippetDTO;
    FirstID, SecondID, CatID: Integer;
    Map: TDictionary<Integer, string>;
begin
    CatID := AddCategoryRaw('content');
    Svc := MakeService;

    Snip := Default(TSnippetDTO);
    Snip.UserID := 1;
    Snip.Title := 'first';
    Snip.Content := '{COUNTER} first';
    Snip.CategoryID := CatID;
    FirstID := Svc.CreateSnippet(Snip, []);

    Snip.Title := 'second';
    Snip.Content := 'plain second';
    SecondID := Svc.CreateSnippet(Snip, []);

    Map := Svc.GetSnippetContentsByIDs([FirstID, SecondID, 999999]);
    try
        Assert.IsNotNull(Map);
        Assert.IsTrue(Map.Count = 2);
        Assert.AreEqual('{COUNTER} first', Map[FirstID]);
        Assert.AreEqual('plain second', Map[SecondID]);
        Assert.IsFalse(Map.ContainsKey(999999));
    finally
        Map.Free;
    end;
end;

procedure TSnippetHeadersTests.UpdateSnippet_RemovesCounterWhenMacroGone;
var
    Svc: ISnippetService;
    Snip, Loaded: TSnippetDTO;
    SnippetID, CatID: Integer;
begin
    CatID := AddCategoryRaw('update');
    Svc := MakeService;

    Snip := Default(TSnippetDTO);
    Snip.UserID := 1;
    Snip.Title := 'update';
    Snip.Content := '{COUNTER}';
    Snip.CategoryID := CatID;
    SnippetID := Svc.CreateSnippet(Snip, []);
    Counters.Take(SnippetID, DefaultCounterParams);
    Assert.IsTrue(SnapshotHasID(Counters.Snapshot, SnippetID));

    Loaded := Svc.GetSnippetByID(SnippetID);
    Loaded.Content := 'echo hi';
    Svc.UpdateSnippet(Loaded, []);

    Assert.IsFalse(SnapshotHasID(Counters.Snapshot, SnippetID));
end;

procedure TSnippetHeadersTests.DeleteSnippet_RemovesCounter;
var
    Svc: ISnippetService;
    Snip: TSnippetDTO;
    SnippetID, CatID: Integer;
begin
    CatID := AddCategoryRaw('delete');
    Svc := MakeService;

    Snip := Default(TSnippetDTO);
    Snip.UserID := 1;
    Snip.Title := 'delete';
    Snip.Content := '{COUNTER}';
    Snip.CategoryID := CatID;
    SnippetID := Svc.CreateSnippet(Snip, []);
    Counters.Take(SnippetID, DefaultCounterParams);
    Assert.IsTrue(SnapshotHasID(Counters.Snapshot, SnippetID));

    Svc.DeleteSnippet(SnippetID);

    Assert.IsFalse(SnapshotHasID(Counters.Snapshot, SnippetID));
end;

{ TCounterRowsTests }

procedure TCounterRowsTests.Rows_UseTitleAndKeepValue;
var
    Entries: TArray<TCounterEntry>;
    Headers: TDictionary<Integer, TSnippetHeaderDTO>;
    Header: TSnippetHeaderDTO;
    Rows: TArray<TCounterRow>;
begin
    SetLength(Entries, 1);
    Entries[0].SnippetID := 42;
    Entries[0].Current := 7;

    Header.ID := 42;
    Header.UserID := 1;
    Header.Title := 'deploy_key';
    Header.CategoryID := 3;
    Headers := TDictionary<Integer, TSnippetHeaderDTO>.Create;
    try
        Headers.Add(42, Header);
        Rows := BuildCounterRows(Entries, Headers);

        Assert.IsTrue(Length(Rows) = 1);
        Assert.AreEqual(42, Rows[0].SnippetID);
        Assert.AreEqual(Int64(7), Rows[0].Current);
        Assert.AreEqual('deploy_key', Rows[0].Title);
        Assert.IsTrue(Rows[0].HasSnippet);
    finally
        Headers.Free;
    end;
end;

procedure TCounterRowsTests.Rows_MissingHeader_GetsFallbackFlag;
var
    Entries: TArray<TCounterEntry>;
    Headers: TDictionary<Integer, TSnippetHeaderDTO>;
    Rows: TArray<TCounterRow>;
begin
    SetLength(Entries, 1);
    Entries[0].SnippetID := 55;
    Entries[0].Current := 2;

    Headers := TDictionary<Integer, TSnippetHeaderDTO>.Create;
    try
        Rows := BuildCounterRows(Entries, Headers);
        Assert.IsFalse(Rows[0].HasSnippet);
        Assert.AreEqual('', Rows[0].Title);
        Assert.AreEqual(Int64(2), Rows[0].Current);
    finally
        Headers.Free;
    end;
end;

procedure TCounterRowsTests.Rows_NilHeaders_AllMissing;
var
    Entries: TArray<TCounterEntry>;
    Rows: TArray<TCounterRow>;
begin
    SetLength(Entries, 1);
    Entries[0].SnippetID := 77;
    Entries[0].Current := 9;

    Rows := BuildCounterRows(Entries, nil);
    Assert.IsFalse(Rows[0].HasSnippet);
    Assert.AreEqual(77, Rows[0].SnippetID);
end;

procedure TCounterRowsTests.Rows_ValidOnly_FiltersDeletedAndNoCounter;
var
    Entries: TArray<TCounterEntry>;
    Headers: TDictionary<Integer, TSnippetHeaderDTO>;
    Contents: TDictionary<Integer, string>;
    Header: TSnippetHeaderDTO;
    Rows: TArray<TCounterRow>;
    InvalidIDs: TArray<Integer>;
begin
    SetLength(Entries, 4);
    Entries[0].SnippetID := 1;
    Entries[0].Current := 7;
    Entries[1].SnippetID := 2;
    Entries[1].Current := 2;
    Entries[2].SnippetID := 3;
    Entries[2].Current := 3;
    Entries[3].SnippetID := 4;
    Entries[3].Current := 4;

    Headers := TDictionary<Integer, TSnippetHeaderDTO>.Create;
    Contents := TDictionary<Integer, string>.Create;
    try
        Header.ID := 1;
        Header.Title := 'keep';
        Headers.Add(1, Header);
        Header.ID := 2;
        Header.Title := 'no counter';
        Headers.Add(2, Header);
        Header.ID := 4;
        Header.Title := 'unknown macro';
        Headers.Add(4, Header);

        Contents.Add(1, '{COUNTER:start=5}');
        Contents.Add(2, 'echo hi');
        Contents.Add(4, '{COUNTERX}');

        Rows := BuildValidCounterRows(Entries, Headers, Contents, InvalidIDs);

        Assert.IsTrue(Length(Rows) = 1);
        Assert.AreEqual(1, Rows[0].SnippetID);
        Assert.AreEqual('keep', Rows[0].Title);
        Assert.AreEqual(Int64(7), Rows[0].Current);
        Assert.IsTrue(Rows[0].HasSnippet);

        Assert.IsTrue(Length(InvalidIDs) = 3);
        Assert.AreEqual(2, InvalidIDs[0]);
        Assert.AreEqual(3, InvalidIDs[1]);
        Assert.AreEqual(4, InvalidIDs[2]);
    finally
        Contents.Free;
        Headers.Free;
    end;
end;

procedure TCounterRowsTests.CounterMacro_RecognizedOnlyAsMacro;
begin
    Assert.IsTrue(TextHasCounterMacro('x {COUNTER} y'));
    Assert.IsTrue(TextHasCounterMacro('{counter:start=5;pad=3}'));
    Assert.IsFalse(TextHasCounterMacro('{COUNTERX}'));
    Assert.IsFalse(TextHasCounterMacro('plain text'));
    Assert.IsFalse(TextHasCounterMacro(''));
end;

end.
