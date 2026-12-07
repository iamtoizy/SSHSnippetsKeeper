unit Tests.Localization;

interface

uses
    Common.Localization,
    DUnitX.TestFramework,
    System.SysUtils
    ;

type
    [TestFixture]
    TLocalizationDiagnosticsTests = class(TObject)
    private
        FDir: string;
        function WriteLanguageFile(const AName, AJson: string): string;
    public
        [Setup]
        procedure Setup;
        [TearDown]
        procedure TearDown;

        [Test]
        procedure MissingKey_ReturnsMarkerAndRecordsIssue;
        [Test]
        procedure MissingKey_Twice_Counted;
        [Test]
        procedure Take_ClearsPending;
        [Test]
        procedure StructuralMiss_KindInvalidStructure;
        [Test]
        procedure MessagesRootMissing_RecordsInvalidStructure;
        [Test]
        procedure FormatError_KindFormatError;
        [Test]
        procedure ExistingKey_NoIssue;
        [Test]
        procedure ApplyTranslations_UnnamedForm_UsesOnlyClassKeys;
        [Test]
        procedure MasterFallback_PrefersSelectedLanguageAndFormatsMissingKey;
        [Test]
        procedure MasterFallback_HandlesMissingBranchAndRecordsIssue;
        [Test]
        procedure BrokenReload_KeepsPreviousSnapshot;
        [Test]
        procedure HelpTexts_MissingKey_ReturnsDefaultsAndRecords;
        [Test]
        procedure HelpTexts_NotObject_RecordsInvalidStructure;
        [Test]
        procedure HelpTexts_Existing_ReturnsValues;
    end;

implementation

uses
    System.IOUtils,
    Vcl.Forms
    ;

type
    TLocalizationTestForm = class(TForm)
    end;

const
    BASE_JSON = '{"Messages":{"Known":{"Text":"ok"}}}';

{ TLocalizationDiagnosticsTests }

procedure TLocalizationDiagnosticsTests.Setup;
begin
    FDir := TPath.Combine(TPath.GetTempPath, 'SSKLoc_' + TGUID.NewGuid.ToString);
    TDirectory.CreateDirectory(FDir);
    TUIStateLoader.ClearPendingLocalizationIssues;
end;

procedure TLocalizationDiagnosticsTests.TearDown;
begin
    TUIStateLoader.ClearPendingLocalizationIssues;
    if TDirectory.Exists(FDir) then
        TDirectory.Delete(FDir, True);
end;

function TLocalizationDiagnosticsTests.WriteLanguageFile(const AName, AJson: string): string;
begin
    Result := TPath.Combine(FDir, AName + '.json');
    TFile.WriteAllText(Result, AJson, TEncoding.UTF8);
end;

procedure TLocalizationDiagnosticsTests.ApplyTranslations_UnnamedForm_UsesOnlyClassKeys;
var
    Form: TLocalizationTestForm;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('forms',
        '{"Caption":"Not a form caption","MainForm":{"Caption":"Main"}}'));
    Form := TLocalizationTestForm.CreateNew(nil);
    try
        Form.Caption := 'Preview';
        Assert.AreEqual('', Form.Name);
        TUIStateLoader.ApplyTranslations(Form);
        Assert.AreEqual('Preview', Form.Caption);

        TUIStateLoader.LoadLanguageFile(WriteLanguageFile('class',
            '{"TLocalizationTestForm":{"Caption":"Translated"}}'));
        TUIStateLoader.ApplyTranslations(Form);
        Assert.AreEqual('Translated', Form.Caption);
    finally
        Form.Free;
    end;
end;

procedure TLocalizationDiagnosticsTests.MissingKey_ReturnsMarkerAndRecordsIssue;
var
    Text: string;
    Issues: TArray<TLocalizationIssue>;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('base', BASE_JSON));

    Text := TUIStateLoader.GetMessage('Known.Missing');
    Assert.IsTrue(Text.StartsWith('[ERROR: Key'));
    Assert.IsTrue(Text.Contains('Known.Missing'));

    Issues := TUIStateLoader.TakePendingLocalizationIssues;
    Assert.AreEqual<Integer>(1, Length(Issues));
    Assert.AreEqual('Known.Missing', Issues[0].Key);
    Assert.AreEqual(Ord(likKeyNotFound), Ord(Issues[0].Kind));
    Assert.AreEqual(1, Issues[0].Count);
end;

procedure TLocalizationDiagnosticsTests.MissingKey_Twice_Counted;
var
    Issues: TArray<TLocalizationIssue>;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('base', BASE_JSON));

    TUIStateLoader.GetMessage('Known.Missing');
    TUIStateLoader.GetMessage('Known.Missing');

    Issues := TUIStateLoader.TakePendingLocalizationIssues;
    Assert.AreEqual<Integer>(1, Length(Issues));
    Assert.AreEqual(2, Issues[0].Count);
end;

procedure TLocalizationDiagnosticsTests.Take_ClearsPending;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('base', BASE_JSON));

    TUIStateLoader.GetMessage('A.B');
    Assert.IsTrue(TUIStateLoader.HasPendingLocalizationIssues);
    Assert.AreEqual<Integer>(1, Length(TUIStateLoader.TakePendingLocalizationIssues));
    Assert.IsFalse(TUIStateLoader.HasPendingLocalizationIssues);
    Assert.AreEqual<Integer>(0, Length(TUIStateLoader.TakePendingLocalizationIssues));
end;

procedure TLocalizationDiagnosticsTests.StructuralMiss_KindInvalidStructure;
var
    Text: string;
    Issues: TArray<TLocalizationIssue>;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('nested', '{"Messages":{"A":{"B":"x"}}}'));

    Text := TUIStateLoader.GetMessage('A.C.D');
    Assert.IsTrue(Text.StartsWith('[ERROR: Invalid JSON structure'));

    Issues := TUIStateLoader.TakePendingLocalizationIssues;
    Assert.AreEqual<Integer>(1, Length(Issues));
    Assert.AreEqual('A.C.D', Issues[0].Key);
    Assert.AreEqual(Ord(likInvalidStructure), Ord(Issues[0].Kind));
end;

procedure TLocalizationDiagnosticsTests.MessagesRootMissing_RecordsInvalidStructure;
var
    Text: string;
    Issues: TArray<TLocalizationIssue>;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('noroot', '{"Messages": "not-an-object"}'));

    Text := TUIStateLoader.GetMessage('Known.Text');
    Assert.IsTrue(Text.StartsWith('[ERROR: Root node'));

    Issues := TUIStateLoader.TakePendingLocalizationIssues;
    Assert.AreEqual<Integer>(1, Length(Issues));
    Assert.AreEqual('Known.Text', Issues[0].Key);
    Assert.AreEqual(Ord(likInvalidStructure), Ord(Issues[0].Kind));
end;

procedure TLocalizationDiagnosticsTests.FormatError_KindFormatError;
var
    Text: string;
    Issues: TArray<TLocalizationIssue>;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('fmt', '{"Messages":{"Fmt":"%d %d"}}'));

    Text := TUIStateLoader.GetMessage('Fmt', ['only-one-arg']);
    Assert.AreEqual('[FORMAT ERROR: Fmt]', Text);

    Issues := TUIStateLoader.TakePendingLocalizationIssues;
    Assert.AreEqual<Integer>(1, Length(Issues));
    Assert.AreEqual('Fmt', Issues[0].Key);
    Assert.AreEqual(Ord(likFormatError), Ord(Issues[0].Kind));
end;

procedure TLocalizationDiagnosticsTests.ExistingKey_NoIssue;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('base', BASE_JSON));

    Assert.AreEqual('ok', TUIStateLoader.GetMessage('Known.Text'));
    Assert.IsFalse(TUIStateLoader.HasPendingLocalizationIssues);
end;

procedure TLocalizationDiagnosticsTests.MasterFallback_PrefersSelectedLanguageAndFormatsMissingKey;
var
    Text: string;
    Issues: TArray<TLocalizationIssue>;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('partial',
        '{"Messages":{"Macro":{"LocalConfirm":"Selected: %s"}}}'));

    Assert.AreEqual('Selected: CMD', TUIStateLoader.GetMessage('Macro.LocalConfirm', ['CMD']));
    Assert.IsFalse(TUIStateLoader.HasPendingLocalizationIssues);
    Text := TUIStateLoader.GetMessage('Macro.LocalConfirmSingle', ['PS']);
    Assert.IsTrue(Text.Contains('PS'), Text);
    Assert.IsFalse(Text.StartsWith('['), Text);
    Assert.IsFalse(Text.Contains('%s'), Text);

    Issues := TUIStateLoader.TakePendingLocalizationIssues;
    Assert.AreEqual<Integer>(1, Length(Issues));
    Assert.AreEqual('Macro.LocalConfirmSingle', Issues[0].Key);
    Assert.AreEqual(Ord(likKeyNotFound), Ord(Issues[0].Kind));
end;

procedure TLocalizationDiagnosticsTests.MasterFallback_HandlesMissingBranchAndRecordsIssue;
var
    Text: string;
    Issues: TArray<TLocalizationIssue>;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('base', BASE_JSON));

    Text := TUIStateLoader.GetMessage('Macro.LocalMultilineOutput');
    Assert.IsTrue(Text.Contains('LOCAL:SINGLE'), Text);
    Issues := TUIStateLoader.TakePendingLocalizationIssues;
    Assert.AreEqual<Integer>(1, Length(Issues));
    Assert.AreEqual('Macro.LocalMultilineOutput', Issues[0].Key);
    Assert.AreEqual(Ord(likInvalidStructure), Ord(Issues[0].Kind));
end;

procedure TLocalizationDiagnosticsTests.BrokenReload_KeepsPreviousSnapshot;
var
    Raised: Boolean;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('one', '{"Messages":{"K":"one"}}'));
    Assert.AreEqual('one', TUIStateLoader.GetMessage('K'));

    Raised := False;
    try
        TUIStateLoader.LoadLanguageFile(WriteLanguageFile('broken', '{ not a json'));
    except
        Raised := True;
    end;
    Assert.IsTrue(Raised, 'Битый JSON должен приводить к исключению');

    Assert.AreEqual('one', TUIStateLoader.GetMessage('K'));
end;

procedure TLocalizationDiagnosticsTests.HelpTexts_MissingKey_ReturnsDefaultsAndRecords;
var
    Title, MainText, ExpText: string;
    Issues: TArray<TLocalizationIssue>;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('help', '{"Messages":{"A":{"B":"x"}}}'));

    TUIStateLoader.GetHelpTexts('A.Missing', Title, MainText, ExpText);

    Assert.AreEqual('Help', Title);
    Assert.AreEqual('Help text not found.', MainText);
    Assert.AreEqual('', ExpText);

    Issues := TUIStateLoader.TakePendingLocalizationIssues;
    Assert.AreEqual<Integer>(1, Length(Issues));
    Assert.AreEqual('A.Missing', Issues[0].Key);
    Assert.AreEqual(Ord(likKeyNotFound), Ord(Issues[0].Kind));
end;

procedure TLocalizationDiagnosticsTests.HelpTexts_NotObject_RecordsInvalidStructure;
var
    Title, MainText, ExpText: string;
    Issues: TArray<TLocalizationIssue>;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('helpstruct', '{"Messages":{"A":{"B":"x"}}}'));

    TUIStateLoader.GetHelpTexts('A.B.C', Title, MainText, ExpText);

    Assert.AreEqual('Help', Title);
    Assert.AreEqual('Help text not found.', MainText);

    Issues := TUIStateLoader.TakePendingLocalizationIssues;
    Assert.AreEqual<Integer>(1, Length(Issues));
    Assert.AreEqual('A.B.C', Issues[0].Key);
    Assert.AreEqual(Ord(likInvalidStructure), Ord(Issues[0].Kind));
end;

procedure TLocalizationDiagnosticsTests.HelpTexts_Existing_ReturnsValues;
var
    Title, MainText, ExpText: string;
begin
    TUIStateLoader.LoadLanguageFile(WriteLanguageFile('helpexisting',
        '{"Messages":{"A":{"B":{"Title":"T","Main":"M","Expanded":"E"}}}}'));

    TUIStateLoader.GetHelpTexts('A.B', Title, MainText, ExpText);

    Assert.AreEqual('T', Title);
    Assert.AreEqual('M', MainText);
    Assert.AreEqual('E', ExpText);
    Assert.IsFalse(TUIStateLoader.HasPendingLocalizationIssues);
end;

end.
