unit Tests.SearchTags;

interface

uses
    DUnitX.TestFramework,
    FireDAC.Comp.Client,
    SnippetRepository
    ;

type
    [TestFixture]
    TSearchTagsTests = class(TObject)
    private
        FConn: TFDConnection;
        FRepo: TSnippetRepository;
        function SchemaPath(const Filename: string): string;
        procedure ExecScript(const Filenames: array of string);
        function AddSnippet(const Title, Content: string; UserID: Integer = 1;
            const Language: string = ''): Integer;
        function AddSnippetInCategory(const Title, Content: string; CategoryID,
            UserID: Integer): Integer;
        procedure AddTag(SnippetID: Integer; const TagName: string);
        procedure SetDates(SnippetID: Integer; CreatedAt, UpdatedAt: Int64);
        procedure AddFavorite(SnippetID: Integer; UserID: Integer);
        procedure SetStats(SnippetID, ExecCount: Integer; LastExecAt: Int64);
    public
        [Setup]
        procedure Setup;
        [TearDown]
        procedure TearDown;
        [Test]
        procedure SimpleMask_FindsByTitle;
        [Test]
        procedure SimpleMask_FindsByTag;
        [Test]
        procedure SimpleMask_NoMatch_ReturnsEmpty;
        [Test]
        procedure SimpleMask_RespectsUserID;
        [Test]
        procedure AdvancedText_BareWord_FindsByTag;
        [Test]
        procedure AdvancedText_BareWord_StillFindsTitle;
        [Test]
        procedure AdvancedText_Exclusion_ByTag;
        [Test]
        procedure AdvancedText_TagFilter_Unchanged;
        [Test]
        procedure Advanced_CatFilter_IncludesDescendants;
        [Test]
        procedure Advanced_CatFilter_CaseInsensitiveAndKeepsUncategorized;
        [Test]
        procedure Advanced_CatFilter_MultipleValuesAreOr;
        [Test]
        procedure Advanced_HostFilter_MatchesLinkedHostsOnly;
        [Test]
        procedure TargetPolicy_DenyWinsAndAmbiguousHostBlocks;
        [Test]
        procedure TargetPolicy_MetadataDenyDoesNotDependOnTitleText;
        [Test]
        procedure TargetPolicy_PreviewUsesDraftWithoutSaving;
        [Test]
        procedure TargetPolicy_LiteralTitleNeedsNoHost;
        [Test]
        procedure TargetPolicy_NamedSetSavedAndDraft;
        [Test]
        procedure AdvancedFTS_BareWord_FindsByTag;
        [Test]
        procedure LanguageLocked_RoundTrip;
        [Test]
        procedure Advanced_LangFilter_SimpleAndFTS;
        [Test]
        procedure Advanced_ContentFilter_NotTitle;
        [Test]
        procedure Advanced_ContentPhrase;
        [Test]
        procedure Advanced_TitlePhrase_Simple;
        [Test]
        procedure AdvancedFTS_BarePhrase;
        [Test]
        procedure AdvancedFTS_ExcludedPhrase;
        [Test]
        procedure Advanced_DateFilters;
        [Test]
        procedure Advanced_LastRunFilter;
        [Test]
        procedure Advanced_ExecCountFilter;
        [Test]
        procedure Advanced_StatsFilters_NoStatsSnippet;
        [Test]
        procedure Advanced_ExcludeFavorites;
        [Test]
        procedure SimpleMask_EscapesWildcards;
        [Test]
        procedure Advanced_TitleValue_EscapesWildcards;
        [Test]
        procedure TagGetByName_EscapesWildcards;
        [Test]
        procedure UserGetByName_EscapesWildcards;
        [Test]
        procedure FTS_Optimize_Statement;
    end;

implementation

uses
    System.SysUtils,
    System.DateUtils,
    System.IOUtils,
    FireDAC.Comp.Script,
    FireDAC.Comp.ScriptCommands,
    FireDAC.Phys.SQLite,
    FireDAC.Phys.SQLiteWrapper.Stat,
    FireDAC.Stan.Def,
    FireDAC.Stan.Async,
    FireDAC.Stan.ExprFuncs,
    FireDAC.ConsoleUI.Wait,
    Common.QueryLanguage,
    Core.Entities.Snippet,
    TagRepository,
    UserRepository,
    HostRepository,
    WindowMonitor
    ;

var
    GDriverLink: TFDPhysSQLiteDriverLink;

function TSearchTagsTests.SchemaPath(const Filename: string): string;
var
    Dir: string;
begin
    Dir := TPath.GetDirectoryName(ParamStr(0));
    repeat
        Result := TPath.Combine(Dir, TPath.Combine('Database', 'Schema', Filename));
        if TFile.Exists(Result) then
            Exit;
        Dir := TPath.GetDirectoryName(Dir);
    until Dir = '';
    raise Exception.Create('Schema file not found: ' + Result);
end;

procedure TSearchTagsTests.ExecScript(const Filenames: array of string);
var
    Script: TFDScript;
    SQL, Path: string;
    I: Integer;
    TableCount: Integer;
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
        // Как в TAppDatabase.InitializeDatabase: ошибка statement обязана
        // прерывать скрипт, иначе сбой применения схемы остаётся незаметным
        Script.ScriptOptions.BreakOnError := True;
        Script.SQLScripts.Add.SQL.Text := SQL;
        Script.ExecuteAll;
        TableCount := FConn.ExecSQLScalar('SELECT COUNT(*) FROM sqlite_master WHERE type = ''table''');
        if TableCount < 5 then
            raise Exception.Create(Format('Schema script did not apply: tables=%d', [TableCount]));
    finally
        Script.Free;
    end;
end;

procedure TSearchTagsTests.Setup;
begin
    FConn := TFDConnection.Create(nil);
    FConn.Params.Add('DriverID=SQLite');
    FConn.Params.Add('Database=:memory:');
    FConn.Connected := True;
    FConn.ExecSQL('PRAGMA foreign_keys = ON');
    ExecScript(['000_schema_init.sql']);
    if FConn.ExecSQLScalar('SELECT COUNT(*) FROM sqlite_master WHERE name = ''snippet_fts''') < 1 then
        raise Exception.Create('snippet_fts missing after schema');
    FConn.ExecSQL('INSERT OR IGNORE INTO users (id, name) VALUES (1, ''Local User'')');
    FConn.ExecSQL('INSERT OR IGNORE INTO users (id, name) VALUES (2, ''Second User'')');
    FRepo := TSnippetRepository.Create(FConn);
end;

procedure TSearchTagsTests.TearDown;
begin
    FreeAndNil(FRepo);
    FreeAndNil(FConn);
end;

function TSearchTagsTests.AddSnippet(const Title, Content: string; UserID: Integer;
    const Language: string): Integer;
begin
    FConn.ExecSQL('INSERT INTO snippets (user_id, title, content) VALUES (?, ?, ?)',
        [UserID, Title, Content]);
    Result := FConn.ExecSQLScalar('SELECT last_insert_rowid()');
    if Language <> '' then
        FConn.ExecSQL('UPDATE snippets SET language = ? WHERE id = ?', [Language, Result]);
end;

function TSearchTagsTests.AddSnippetInCategory(const Title, Content: string;
    CategoryID, UserID: Integer): Integer;
begin
    Result := AddSnippet(Title, Content, UserID);
    FConn.ExecSQL('UPDATE snippets SET category_id = ? WHERE id = ?', [CategoryID, Result]);
end;

procedure TSearchTagsTests.AddTag(SnippetID: Integer; const TagName: string);
begin
    FConn.ExecSQL('INSERT OR IGNORE INTO tags (name) VALUES (?)', [TagName]);
    FConn.ExecSQL('INSERT INTO snippet_tags (snippet_id, tag_id) VALUES (?, ?)',
        [SnippetID, FConn.ExecSQLScalar('SELECT id FROM tags WHERE name = ?', [TagName])]);
end;

procedure TSearchTagsTests.SetDates(SnippetID: Integer; CreatedAt, UpdatedAt: Int64);
begin
    FConn.ExecSQL('UPDATE snippets SET created_at = ?, updated_at = ? WHERE id = ?',
        [CreatedAt, UpdatedAt, SnippetID]);
end;

procedure TSearchTagsTests.AddFavorite(SnippetID: Integer; UserID: Integer);
begin
    FConn.ExecSQL('INSERT OR IGNORE INTO snippet_favorites (user_id, snippet_id) VALUES (?, ?)',
        [UserID, SnippetID]);
end;

procedure TSearchTagsTests.SetStats(SnippetID, ExecCount: Integer; LastExecAt: Int64);
begin
    FConn.ExecSQL('INSERT INTO snippet_stats (snippet_id, exec_count, last_exec_at) ' +
        'VALUES (?, ?, ?) ON CONFLICT(snippet_id) DO UPDATE SET ' +
        'exec_count = excluded.exec_count, last_exec_at = excluded.last_exec_at',
        [SnippetID, ExecCount, LastExecAt]);
end;

procedure TSearchTagsTests.SimpleMask_FindsByTitle;
begin
    AddSnippet('nginx restart', 'systemctl restart nginx');
    Assert.AreEqual(1, Integer(Length(FRepo.SearchByMaskSimple('nginx', 1))));
end;

procedure TSearchTagsTests.SimpleMask_FindsByTag;
var
    ID: Integer;
begin
    ID := AddSnippet('run script', './deploy.sh');
    AddTag(ID, 'deploy-prod');
    Assert.AreEqual(1, Integer(Length(FRepo.SearchByMaskSimple('deploy', 1))));
    Assert.AreEqual(0, Integer(Length(FRepo.SearchByMaskSimple('zzz-nope', 1))));
end;

procedure TSearchTagsTests.SimpleMask_NoMatch_ReturnsEmpty;
begin
    AddSnippet('nginx restart', 'systemctl restart nginx');
    Assert.AreEqual(0, Integer(Length(FRepo.SearchByMaskSimple('apache', 1))));
end;

procedure TSearchTagsTests.SimpleMask_RespectsUserID;
var
    ID1, ID2: Integer;
begin
    ID1 := AddSnippet('user one snippet', 'echo one', 1);
    AddTag(ID1, 'shared-tag');
    ID2 := AddSnippet('user two snippet', 'echo two', 2);
    AddTag(ID2, 'shared-tag');
    Assert.AreEqual(1, Integer(Length(FRepo.SearchByMaskSimple('shared-tag', 1))));
    Assert.AreEqual('user one snippet', FRepo.SearchByMaskSimple('shared-tag', 1)[0].Title);
    Assert.AreEqual(1, Integer(Length(FRepo.SearchByMaskSimple('shared-tag', 2))));
    Assert.AreEqual('user two snippet', FRepo.SearchByMaskSimple('shared-tag', 2)[0].Title);
end;

procedure TSearchTagsTests.AdvancedText_BareWord_FindsByTag;
var
    ID: Integer;
    Found: TArray<TSnippetDTO>;
begin
    ID := AddSnippet('run script', './deploy.sh');
    AddTag(ID, 'deploy-prod');
    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('deploy'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('run script', Found[0].Title);
end;

procedure TSearchTagsTests.AdvancedText_BareWord_StillFindsTitle;
var
    Found: TArray<TSnippetDTO>;
begin
    AddSnippet('nginx restart', 'systemctl restart nginx');
    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('nginx'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
end;

procedure TSearchTagsTests.AdvancedText_Exclusion_ByTag;
var
    DockerID: Integer;
    Found: TArray<TSnippetDTO>;
begin
    DockerID := AddSnippet('docker ps', 'docker ps -a');
    AddTag(DockerID, 'docker');
    AddSnippet('plain script', 'echo hello');
    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('-docker'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('plain script', Found[0].Title);
end;

procedure TSearchTagsTests.AdvancedText_TagFilter_Unchanged;
var
    ID: Integer;
    Found: TArray<TSnippetDTO>;
begin
    ID := AddSnippet('run script', './deploy.sh');
    AddTag(ID, 'deploy-prod');
    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('tag:deploy'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('run script', Found[0].Title);
end;

procedure TSearchTagsTests.Advanced_CatFilter_IncludesDescendants;
var
    Found: TArray<TSnippetDTO>;
begin
    FConn.ExecSQL('INSERT INTO snippet_categories (id, user_id, name, parent_id) VALUES (1, 1, ''Net'', NULL)');
    FConn.ExecSQL('INSERT INTO snippet_categories (id, user_id, name, parent_id) VALUES (2, 1, ''WiFi'', 1)');
    FConn.ExecSQL('INSERT INTO snippet_categories (id, user_id, name, parent_id) VALUES (3, 1, ''Guest'', 2)');
    FConn.ExecSQL('INSERT INTO snippet_categories (id, user_id, name, parent_id) VALUES (4, 1, ''Storage'', NULL)');

    AddSnippetInCategory('root cmd', 'echo root', 1, 1);
    AddSnippetInCategory('child cmd', 'echo child', 2, 1);
    AddSnippetInCategory('grandchild cmd', 'echo grandchild', 3, 1);
    AddSnippetInCategory('storage cmd', 'echo storage', 4, 1);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('cat:net'), False, 1);
    Assert.AreEqual(3, Integer(Length(Found)));

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('cat:net'), True, 1);
    Assert.AreEqual(3, Integer(Length(Found)));
end;

procedure TSearchTagsTests.Advanced_CatFilter_CaseInsensitiveAndKeepsUncategorized;
var
    Found: TArray<TSnippetDTO>;
begin
    FConn.ExecSQL('INSERT INTO snippet_categories (id, user_id, name) VALUES (1, 1, ''Network'')');
    AddSnippetInCategory('case cat', 'echo case', 1, 1);
    AddSnippet('plain uncategorized', 'echo plain');

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('CAT:network'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('case cat', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('plain'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('plain uncategorized', Found[0].Title);
end;

procedure TSearchTagsTests.TargetPolicy_DenyWinsAndAmbiguousHostBlocks;
var
    SnippetID: Integer;
    Window: TWindowMonitorInfo;
    Reason: string;
begin
    SnippetID := AddSnippet('policy', 'echo safe');
    Window := Default(TWindowMonitorInfo);
    Window.WindowTitle := 'test';
    FConn.ExecSQL('INSERT INTO snippet_window_rules(snippet_id,effect,title_pattern) VALUES(?,''allow'',''test''),(?,''deny'',''prod'')', [SnippetID, SnippetID]);
    Assert.IsTrue(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Window.WindowTitle := 'test prod';
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetDenied', Reason);
    Window.WindowTitle := 'stage';
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetNoAllow', Reason);
    FConn.ExecSQL('INSERT INTO hosts(id,user_id,name,hostname) VALUES(701,1,''first'',''test.invalid''),(702,1,''second'',''test.invalid'')');
    FConn.ExecSQL('INSERT INTO snippet_hosts(snippet_id,host_id) VALUES(?,701)', [SnippetID]);
    Window.WindowTitle := 'ssh test.invalid';
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetAmbiguous', Reason);
    FConn.ExecSQL('DELETE FROM hosts WHERE id = 702');
    Assert.IsTrue(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    FConn.ExecSQL('UPDATE snippet_window_rules SET title_pattern = ''['' WHERE effect = ''deny'' AND snippet_id = ?', [SnippetID]);
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetRuleError', Reason);
end;

procedure TSearchTagsTests.TargetPolicy_MetadataDenyDoesNotDependOnTitleText;
var
    SnippetID: Integer;
    Window: TWindowMonitorInfo;
    Reason: string;
begin
    SnippetID := AddSnippet('metadata policy', 'echo safe');
    FConn.ExecSQL('INSERT INTO hosts(id,user_id,name,hostname,env) VALUES ' +
        '(701,1,''alpha'',''alpha.invalid'',''test''),(702,1,''beta'',''beta.invalid'',''prod'')');
    FConn.ExecSQL('INSERT INTO host_groups(id,user_id,name) VALUES(801,1,''ops'')');
    FConn.ExecSQL('INSERT INTO host_group_links(host_id,group_id) VALUES(701,801),(702,801)');
    FConn.ExecSQL('INSERT INTO snippet_window_rules(snippet_id,effect,notes) VALUES(?,?,?),(?,?,?)',
        [SnippetID, 'allow', HostMetadataRulePrefix + 'group=ops',
         SnippetID, 'deny', HostMetadataRulePrefix + 'env=prod']);
    Window := Default(TWindowMonitorInfo);
    Window.WindowTitle := 'ssh alpha.invalid';
    Assert.IsTrue(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Window.WindowTitle := 'ssh beta.invalid';
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetDenied', Reason);
    Window.WindowTitle := 'ssh unknown.invalid';
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetUnknown', Reason);
    FConn.ExecSQL('UPDATE snippet_window_rules SET notes = ? WHERE snippet_id = ? AND effect = ''allow''',
        [HostMetadataRulePrefix + 'name=beta', SnippetID]);
    Window.WindowTitle := 'ssh alpha.invalid';
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetNoAllow', Reason);
end;

procedure TSearchTagsTests.TargetPolicy_PreviewUsesDraftWithoutSaving;
var
    SnippetID: Integer;
    Window: TWindowMonitorInfo;
    Draft: TSnippetTargetDraft;
    Detail: TTargetPolicyDetail;
    Reason: string;
begin
    SnippetID := AddSnippet('draft policy', 'echo safe');
    FConn.ExecSQL('INSERT INTO hosts(id,user_id,name,hostname,env) VALUES ' +
        '(701,1,''alpha'',''alpha.invalid'',''test''),(702,1,''beta'',''beta.invalid'',''prod'')');
    FConn.ExecSQL('INSERT INTO snippet_hosts(snippet_id,host_id) VALUES(?,702)', [SnippetID]);
    FConn.ExecSQL('INSERT INTO snippet_window_rules(snippet_id,effect,title_pattern,notes) ' +
        'VALUES(?,''allow'',''beta'',?)', [SnippetID, SnippetTargetDialogRule]);
    FConn.ExecSQL('INSERT INTO snippet_window_rules(snippet_id,effect,notes) ' +
        'VALUES(?,''allow'',?)', [SnippetID, HostMetadataRulePrefix + 'env=prod']);
    Window := Default(TWindowMonitorInfo);
    Window.WindowTitle := 'ssh alpha.invalid';
    Draft := Default(TSnippetTargetDraft);
    Draft.AllowTitle := 'invalid$';
    Draft.ReplaceMetadata := True;
    Draft.Metadata[0] := 'env=test';
    Assert.IsTrue(PreviewSnippetWindow(FConn, SnippetID, 1, Window, nil, Draft, Reason, Detail));
    Assert.AreEqual('alpha', Detail.HostName);
    Assert.AreEqual('test', Detail.Environment);
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetHostNotSelected', Reason);
    Draft.DenyTitle := '^ssh alpha';
    Assert.IsFalse(PreviewSnippetWindow(FConn, SnippetID, 1, Window, nil, Draft, Reason, Detail));
    Assert.AreEqual('Terminal.TargetDenied', Reason);
    Window.WindowTitle := 'ssh beta.invalid';
    Assert.IsFalse(PreviewSnippetWindow(FConn, SnippetID, 1, Window, nil, Draft, Reason, Detail));
    Assert.AreEqual('Terminal.TargetNoAllow', Reason);
    Assert.AreEqual('env=test', Detail.Condition);
    Assert.IsTrue(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Draft.Hosts := [701];
    Assert.IsFalse(PreviewSnippetWindow(FConn, SnippetID, 1, Window, nil, Draft, Reason, Detail));
    Assert.AreEqual('Terminal.TargetHostNotSelected', Reason);
end;

procedure TSearchTagsTests.TargetPolicy_LiteralTitleNeedsNoHost;
var
    SnippetID: Integer;
    Window: TWindowMonitorInfo;
    Draft: TSnippetTargetDraft;
    Detail: TTargetPolicyDetail;
    Reason: string;
begin
    SnippetID := AddSnippet('literal policy', 'echo safe');
    FConn.ExecSQL('INSERT INTO snippet_window_rules(snippet_id,effect,title_pattern,pattern_mode,notes) ' +
        'VALUES(?,''allow'',''TEST-OPS'',''contains'',?)', [SnippetID, SnippetTargetDialogRule]);
    Window := Default(TWindowMonitorInfo);
    Window.WindowTitle := 'prod console - TEST-OPS';
    Assert.IsTrue(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Window.WindowTitle := 'prod console';
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetNoAllow', Reason);
    FConn.ExecSQL('INSERT INTO hosts(id,user_id,name,hostname,env) VALUES(701,1,''alpha'',''alpha.invalid'',''test'')');
    FConn.ExecSQL('INSERT INTO snippet_window_rules(snippet_id,effect,notes) VALUES(?,''allow'',?)',
        [SnippetID, HostMetadataRulePrefix + 'env=test']);
    Assert.IsFalse(AllowsSnippetTarget(FConn, FConn.ExecSQLScalar('SELECT MAX(id) FROM snippets'), 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetUnknown', Reason);
    Draft := Default(TSnippetTargetDraft);
    Draft.LiteralTitle := True;
    Draft.AllowTitle := 'TEST-OPS';
    Assert.IsFalse(PreviewSnippetWindow(FConn, SnippetID, 1, Window, nil, Draft, Reason, Detail));
    Assert.AreEqual('Terminal.TargetUnknown', Reason);
    Assert.IsFalse(Detail.TitleMatched);
    Window.WindowTitle := 'prod console - TEST-OPS';
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetUnknown', Reason);
    Assert.IsFalse(PreviewSnippetWindow(FConn, SnippetID, 1, Window, nil, Draft, Reason, Detail));
    Assert.AreEqual('Terminal.TargetUnknown', Reason);
    Assert.IsTrue(Detail.TitleMatched);
    Draft.ReplaceMetadata := True;
    Assert.IsTrue(PreviewSnippetWindow(FConn, SnippetID, 1, Window, nil, Draft, Reason, Detail));
end;

procedure TSearchTagsTests.TargetPolicy_NamedSetSavedAndDraft;
var
    SnippetID: Integer;
    Window: TWindowMonitorInfo;
    Draft: TSnippetTargetDraft;
    Detail: TTargetPolicyDetail;
    Reason: string;
begin
    SnippetID := AddSnippet('named policy', 'echo safe');
    FConn.ExecSQL('INSERT INTO window_title_rule_sets(id,user_id,name) VALUES(800,1,''Ops'')');
    FConn.ExecSQL('INSERT INTO snippet_window_rule_sets(snippet_id,user_id,set_id) VALUES(?,1,800)', [SnippetID]);
    FConn.ExecSQL('INSERT INTO window_title_set_rules(set_id,effect,title_pattern,name,enabled) VALUES ' +
        '(800,''allow'',''^ops:'',''Ops terminal'',1), (800,''deny'',''prod$'',''Production'',1), ' +
        '(800,''deny'',''test$'',''Disabled'',0)');
    Window := Default(TWindowMonitorInfo);
    Window.WindowTitle := 'OPS: test';
    Assert.IsTrue(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Window.WindowTitle := 'other';
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetSetNoAllow', Reason);
    Window.WindowTitle := 'OPS: prod';
    Draft := Default(TSnippetTargetDraft);
    Assert.IsFalse(PreviewSnippetWindow(FConn, SnippetID, 1, Window, nil, Draft, Reason, Detail));
    Assert.AreEqual('Terminal.TargetSetDenied', Reason);
    Assert.AreEqual('Ops', Detail.RuleSetName);
    Assert.AreEqual('Ops terminal', string.Join(',', Detail.MatchedSetAllows));
    Assert.AreEqual('Production', string.Join(',', Detail.MatchedSetDenies));
    Draft.ReplaceTitleRuleSet := True;
    Assert.IsTrue(PreviewSnippetWindow(FConn, SnippetID, 1, Window, nil, Draft, Reason, Detail));
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Draft.TitleRuleSetID := 800;
    Assert.IsFalse(PreviewSnippetWindow(FConn, SnippetID, 1, Window, nil, Draft, Reason, Detail));
    Assert.AreEqual('Terminal.TargetSetDenied', Reason);
    FConn.ExecSQL('DELETE FROM window_title_set_rules WHERE effect = ''allow''');
    Window.WindowTitle := 'other';
    Assert.IsTrue(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    FConn.ExecSQL('INSERT INTO snippet_window_rules(snippet_id,effect,title_pattern) VALUES(?,''deny'',''other'')', [SnippetID]);
    Assert.IsFalse(AllowsSnippetTarget(FConn, SnippetID, 1, Window, Reason));
    Assert.AreEqual('Terminal.TargetDenied', Reason);
end;

procedure TSearchTagsTests.Advanced_HostFilter_MatchesLinkedHostsOnly;
var
    LinkedID, OtherID: Integer;
    Results: TArray<TSnippetDTO>;
begin
    LinkedID := AddSnippet('inventory linked', 'echo linked');
    OtherID := AddSnippet('inventory unlinked', 'echo unlinked');
    FConn.ExecSQL('INSERT INTO hosts(id, user_id, name, hostname) VALUES(701, 1, ''QA server'', ''qa-01.invalid'')');
    FConn.ExecSQL('INSERT INTO snippet_hosts(snippet_id, host_id) VALUES(?, 701)', [LinkedID]);
    Results := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('HOST:"qa server" host:missing'), True, 1);
    Assert.AreEqual(1, Integer(Length(Results)));
    Assert.AreEqual(LinkedID, Results[0].ID);
    Results := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('host:QA-01.invalid'), False, 1);
    Assert.AreEqual(1, Integer(Length(Results)));
    Assert.AreEqual(LinkedID, Results[0].ID);
    Results := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('host:%'), False, 1);
    Assert.AreEqual(0, Integer(Length(Results)));
    Results := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('title:unlinked'), False, 1);
    Assert.AreEqual(1, Integer(Length(Results)));
    Assert.AreEqual(OtherID, Results[0].ID);
end;

procedure TSearchTagsTests.Advanced_CatFilter_MultipleValuesAreOr;
var
    Found: TArray<TSnippetDTO>;
begin
    FConn.ExecSQL('INSERT INTO snippet_categories (id, user_id, name) VALUES (1, 1, ''Net'')');
    FConn.ExecSQL('INSERT INTO snippet_categories (id, user_id, name) VALUES (2, 1, ''Storage'')');
    AddSnippetInCategory('net cmd', 'echo net', 1, 1);
    AddSnippetInCategory('storage cmd', 'echo storage', 2, 1);
    AddSnippet('other cmd', 'echo other');

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('cat:net cat:storage'), False, 1);
    Assert.AreEqual(2, Integer(Length(Found)));
end;

procedure TSearchTagsTests.AdvancedFTS_BareWord_FindsByTag;
var
    ID: Integer;
    Found: TArray<TSnippetDTO>;
begin
    ID := AddSnippet('run script', './deploy.sh');
    AddTag(ID, 'deploy-prod');
    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('deploy'), True, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('run script', Found[0].Title);
end;

procedure TSearchTagsTests.LanguageLocked_RoundTrip;
var
    Snippet, Loaded: TSnippetDTO;
    ID: Integer;
begin
    FConn.ExecSQL('INSERT OR IGNORE INTO snippet_categories (id, user_id, name) VALUES (1, 1, ''General'')');

    Snippet := Default(TSnippetDTO);
    Snippet.UserID := 1;
    Snippet.CategoryID := 1;
    Snippet.Title := 'locked language';
    Snippet.Content := 'Get-Service | Where-Object { $_.Status -eq ''Running'' }';
    Snippet.Language := 'powershell';
    Snippet.LanguageLocked := True;
    Snippet.CreatedAt := 1700000000;

    ID := FRepo.Add(Snippet);
    try
        Loaded := FRepo.GetById(ID);
        Assert.AreEqual('powershell', Loaded.Language);
        Assert.IsTrue(Loaded.LanguageLocked);

        Loaded.Language := 'bat';
        Loaded.LanguageLocked := False;
        FRepo.Update(Loaded);

        Loaded := FRepo.GetById(ID);
        Assert.AreEqual('bat', Loaded.Language);
        Assert.IsFalse(Loaded.LanguageLocked);
    finally
        FConn.ExecSQL('DELETE FROM snippets WHERE id = ?', [ID]);
    end;
end;

procedure TSearchTagsTests.Advanced_LangFilter_SimpleAndFTS;
var
    Found: TArray<TSnippetDTO>;
begin
    AddSnippet('ps helper', 'Get-Service check', 1, 'powershell');
    AddSnippet('bash helper', 'ls -la', 1, 'bash');
    AddSnippet('bat helper', 'dir /w', 1, 'batch');

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('lang:powershell'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('ps helper', Found[0].Title);

    // Несколько lang: - достаточно любого
    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('lang:powershell lang:batch'), False, 1);
    Assert.AreEqual(2, Integer(Length(Found)));

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('lang:zzz'), False, 1);
    Assert.AreEqual(0, Integer(Length(Found)));

    // FTS-режим: язык + полнотекстовое слово
    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('lang:powershell service'), True, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('ps helper', Found[0].Title);
end;

procedure TSearchTagsTests.Advanced_ContentFilter_NotTitle;
var
    Found: TArray<TSnippetDTO>;
begin
    // Слово только в заголовке - content: не должно находить
    AddSnippet('systemctl helper', 'nothing here', 1);
    AddSnippet('plain', 'systemctl restart nginx', 1);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('content:systemctl'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('plain', Found[0].Title);

    // Для сравнения: голое слово ищет и по заголовку
    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('systemctl'), False, 1);
    Assert.AreEqual(2, Integer(Length(Found)));

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('content:systemctl'), True, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('plain', Found[0].Title);
end;

procedure TSearchTagsTests.Advanced_ContentPhrase;
var
    Found: TArray<TSnippetDTO>;
begin
    AddSnippet('compose up', 'docker compose up -d', 1);
    AddSnippet('compose down', 'docker compose down', 1);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('content:"compose up"'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('compose up', Found[0].Title);
end;

procedure TSearchTagsTests.Advanced_TitlePhrase_Simple;
var
    Found: TArray<TSnippetDTO>;
begin
    AddSnippet('nginx config backup', 'echo one', 1);
    AddSnippet('config nginx backup', 'echo two', 1);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('title:"nginx config"'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('nginx config backup', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('"config backup"'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('nginx config backup', Found[0].Title);
end;

procedure TSearchTagsTests.AdvancedFTS_BarePhrase;
var
    ID: Integer;
    Found: TArray<TSnippetDTO>;
begin
    ID := AddSnippet('run script', './deploy.sh');
    AddTag(ID, 'deploy-prod');

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('"run script"'), True, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('run script', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('"script run"'), True, 1);
    Assert.AreEqual(0, Integer(Length(Found)));
end;

procedure TSearchTagsTests.AdvancedFTS_ExcludedPhrase;
var
    Found: TArray<TSnippetDTO>;
begin
    AddSnippet('docker ps listing', 'docker ps -a', 1);
    AddSnippet('plain script', 'echo hello', 1);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('"docker ps"'), True, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('docker ps listing', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('-"docker ps"'), True, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('plain script', Found[0].Title);
end;

procedure TSearchTagsTests.Advanced_DateFilters;
var
    IDA, IDB: Integer;
    Found: TArray<TSnippetDTO>;
begin
    // Даты задаются локальным epoch - тест не зависит от часового пояса
    IDA := AddSnippet('old snippet', 'echo old');
    IDB := AddSnippet('new snippet', 'echo new');
    SetDates(IDA,
        DateTimeToUnix(EncodeDate(2024, 3, 15), False),
        DateTimeToUnix(EncodeDate(2024, 3, 16), False));
    SetDates(IDB,
        DateTimeToUnix(EncodeDate(2025, 7, 2), False),
        DateTimeToUnix(EncodeDate(2025, 7, 3), False));

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('created:2024-03-15'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('old snippet', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('created:>=2025-01-01'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('new snippet', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('created:<2025-01-01'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('old snippet', Found[0].Title);

    // Целый месяц по updated_at
    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('updated:2025-07'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('new snippet', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('created:2024-03-20'), False, 1);
    Assert.AreEqual(0, Integer(Length(Found)));
end;

procedure TSearchTagsTests.Advanced_LastRunFilter;
var
    IDA, IDB: Integer;
    Found: TArray<TSnippetDTO>;
begin
    IDA := AddSnippet('ran early', 'echo early');
    IDB := AddSnippet('ran late', 'echo late');
    SetStats(IDA, 3, DateTimeToUnix(EncodeDate(2025, 6, 1), False));
    SetStats(IDB, 7, DateTimeToUnix(EncodeDate(2025, 11, 20), False));

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('last_run:>2025-11-01'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('ran late', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('last_run:2025-06'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('ran early', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('last_run:<2025-01-01'), False, 1);
    Assert.AreEqual(0, Integer(Length(Found)));
end;

procedure TSearchTagsTests.Advanced_ExecCountFilter;
var
    IDA, IDB: Integer;
    Found: TArray<TSnippetDTO>;
begin
    IDA := AddSnippet('rare', 'echo rare');
    IDB := AddSnippet('often', 'echo often');
    SetStats(IDA, 2, DateTimeToUnix(EncodeDate(2025, 11, 1), False));
    SetStats(IDB, 9, DateTimeToUnix(EncodeDate(2025, 11, 2), False));

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('exec_count>5'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('often', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('exec_count<=2'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('rare', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('exec_count=9'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('often', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('exec_count>=10'), False, 1);
    Assert.AreEqual(0, Integer(Length(Found)));
end;

procedure TSearchTagsTests.Advanced_StatsFilters_NoStatsSnippet;
var
    WithStats, WithoutStats: Integer;
    Found: TArray<TSnippetDTO>;
begin
    WithStats := AddSnippet('with stats', 'echo a');
    WithoutStats := AddSnippet('without stats', 'echo b');
    SetStats(WithStats, 4, DateTimeToUnix(EncodeDate(2025, 11, 1), False));

    // Сниппет без записи в snippet_stats должен находиться как exec_count = 0
    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('exec_count=0'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('without stats', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('exec_count>0'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('with stats', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('last_run:>2025-01-01'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('with stats', Found[0].Title);
end;

procedure TSearchTagsTests.Advanced_ExcludeFavorites;
var
    FavID, PlainID, OtherID: Integer;
    Found: TArray<TSnippetDTO>;
begin
    // Оба сниппета пользователя 1 содержат "fav" в тексте: если бы -fav
    // исключал слово, а не работал флагом, остались бы 0 строк
    FavID := AddSnippet('my fav command', 'echo favorite', 1);
    PlainID := AddSnippet('plain script', 'echo my fav', 1);
    OtherID := AddSnippet('other script', 'echo other', 2);
    AddFavorite(FavID, 1);
    AddFavorite(OtherID, 2);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('fav'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('my fav command', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('-fav'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('plain script', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('fav'), False, 2);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('other script', Found[0].Title);

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('-fav'), False, 2);
    Assert.AreEqual(0, Integer(Length(Found)));
end;

procedure TSearchTagsTests.SimpleMask_EscapesWildcards;
begin
    AddSnippet('Rate 100% done', 'echo percent');
    AddSnippet('Rate 100X done', 'echo x');
    AddSnippet('my_file backup', 'echo underscore');
    AddSnippet('myfile backup', 'echo none');

    Assert.AreEqual(1, Integer(Length(FRepo.SearchByMaskSimple('100%', 1))));
    Assert.AreEqual('Rate 100% done', FRepo.SearchByMaskSimple('100%', 1)[0].Title);
    Assert.AreEqual(1, Integer(Length(FRepo.SearchByMaskSimple('my_file', 1))));
    Assert.AreEqual('my_file backup', FRepo.SearchByMaskSimple('my_file', 1)[0].Title);
end;

procedure TSearchTagsTests.Advanced_TitleValue_EscapesWildcards;
var
    Found: TArray<TSnippetDTO>;
begin
    AddSnippet('alpha_beta command', 'echo one');
    AddSnippet('alphaXbeta command', 'echo two');

    Found := FRepo.SearchAdvanced(TQueryLanguageParser.Parse('title:alpha_beta'), False, 1);
    Assert.AreEqual(1, Integer(Length(Found)));
    Assert.AreEqual('alpha_beta command', Found[0].Title);
end;

procedure TSearchTagsTests.TagGetByName_EscapesWildcards;
var
    Repo: TTagRepository;
begin
    FConn.ExecSQL('INSERT OR IGNORE INTO tags (name) VALUES (''net_5'')');
    FConn.ExecSQL('INSERT OR IGNORE INTO tags (name) VALUES (''netX5'')');

    Repo := TTagRepository.Create(FConn);
    try
        Assert.AreEqual(1, Integer(Length(Repo.GetByName('net_5'))));
        Assert.AreEqual('net_5', Repo.GetByName('net_5')[0].Name);
    finally
        Repo.Free;
    end;
end;

procedure TSearchTagsTests.UserGetByName_EscapesWildcards;
var
    Repo: TUserRepository;
begin
    FConn.ExecSQL('INSERT OR IGNORE INTO users (id, name) VALUES (3, ''jo_ne'')');
    FConn.ExecSQL('INSERT OR IGNORE INTO users (id, name) VALUES (4, ''joXne'')');

    Repo := TUserRepository.Create(FConn);
    try
        Assert.AreEqual(1, Integer(Length(Repo.GetByName('jo_ne'))));
    finally
        Repo.Free;
    end;
end;

procedure TSearchTagsTests.FTS_Optimize_Statement;
var
    ID: Integer;
begin
    ID := AddSnippet('optimize me', 'fts maintenance');
    AddTag(ID, 'maintenance');

    Assert.AreEqual(1, Integer(FConn.ExecSQLScalar('SELECT COUNT(*) FROM snippet_fts')));
    FConn.ExecSQL('INSERT INTO snippet_fts(snippet_fts) VALUES(''optimize'')');
    Assert.AreEqual(1, Integer(FConn.ExecSQLScalar('SELECT COUNT(*) FROM snippet_fts')));
end;

end.
