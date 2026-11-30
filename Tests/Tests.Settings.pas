unit Tests.Settings;

interface

uses
    DUnitX.TestFramework,
    Core.Interfaces.App,
    Core.Interfaces.Settings,
    Common.Settings,
    FireDAC.Comp.Client,
    SettingsFormUI,
    Vcl.ExtCtrls,
    System.SysUtils
    ;

type
    [TestFixture]
    TSettingsDpapiTests = class(TObject)
    public
        [Test]
        procedure ProtectSecret_RoundtripsThroughUnprotect;
        [Test]
        procedure ProtectSecret_IdempotentOnProtected;
        [Test]
        procedure ProtectSecret_EmptyStaysEmpty;
        [Test]
        procedure Unprotect_PassthroughForPlainText;
        [Test]
        procedure Unprotect_EmptyInput_EmptyResult;
        [Test]
        procedure IsProtectedSecret_Boundaries;
        [Test]
        procedure WipeSecretBytes_NilsArray;
    end;

    [TestFixture]
    TSettingsManagerTests = class(TObject)
    private
        function SettingsPath: string;
        function TemplatePath: string;
    public
        [Setup]
        procedure Setup;
        [TearDown]
        procedure TearDown;

        [Test]
        procedure SaveLoad_Roundtrip_EncryptsKeys_NoPlaintext;
        [Test]
        procedure Save_PlaceholderStaysPlain;
        [Test]
        procedure Load_MissingFile_CopiesTemplate;
        [Test]
        procedure Load_MissingTemplate_UsesEmptyConfig;
        [Test]
        procedure Load_NormalizesLegacyDpapi2Prefix;
        [Test]
        procedure Load_CorruptFile_FallsBackToDefaults;
        [Test]
        procedure Load_InvalidAllowedApplications_DropsInvalidItems;
        [Test]
        procedure SaveLoad_Roundtrip_PreservesAllowedApplications;
        [Test]
        procedure SaveLoad_Roundtrip_PreservesGlobalDenyRules;
        [Test]
        procedure Load_InvalidGlobalDenyRules_DropsBadPatterns;
        [Test]
        procedure Load_MissingGlobalDenyNode_RestoresEmpty;
        [Test]
        procedure SaveLoad_Roundtrip_PreservesAutoExport;
        [Test]
        procedure Load_MissingAutoExportNode_RestoresDefaults;
        [Test]
        procedure Load_BadAutoExportInterval_FallsBackToDefault;
        [Test]
        procedure HistoryPaths_WeightsAndLimitsAreIndependent;
        [Test]
        procedure HistoryPaths_LoadLegacyAndRoundtripSources;
        [Test]
        procedure Template_ContainsLocalDefaults;
    end;

    [TestFixture]
    TSettingsDbSecurityTests = class(TObject)
    private
        function SettingsPath: string;
    public
        [Setup]
        procedure Setup;
        [TearDown]
        procedure TearDown;

        [Test]
        procedure SaveLoad_Roundtrip_PreservesDbSecurity;
        [Test]
        procedure Save_DbKeyStoredAsDpapiBlob_NoPlaintext;
        [Test]
        procedure Load_MissingDbNode_RestoresDefaults;
        [Test]
        procedure Load_InvalidDbModes_FallBackToDefaults;
        [Test]
        procedure Load_PassphraseNotRemembered_StaleKeyCleared;
        [Test]
        procedure StoredKeyMaterial_DpapiBlob_ReturnsBase64Key;
        [Test]
        procedure StoredKeyMaterial_PlainBase64_ReturnsSameKey;
        [Test]
        procedure StoredKeyMaterial_GarbageOrWrongLength_ReturnsEmpty;
        [Test]
        procedure ClearUnrememberedDbKey_OnlyPassphraseWithoutRemember;
        [Test]
        procedure ClearUnrememberedDbKey_SweepsUnrememberedProfiles;
        [Test]
        procedure PinDbKey_Passphrase_ForcedAlwaysRemembers;
        [Test]
        procedure PinDbKey_Passphrase_NoForce_RespectsRememberFlag;
        [Test]
        procedure PinDbKey_Dpapi_RebindsKeyToLocalMachine;
        [Test]
        procedure NormalizeDbProfilePath_NormalizesCaseAndSpecial;
        [Test]
        procedure FindDbProfile_MatchesCaseInsensitively;
        [Test]
        procedure SaveDbProfile_UpsertsByPath;
        [Test]
        procedure DeleteDbProfile_RemovesOnlyTarget;
        [Test]
        procedure GetDbProfile_MissingReturnsDpapiDefault;
        [Test]
        procedure PinDbKeyTo_CreatesProfile_AndRespectsRememberFlag;
        [Test]
        procedure PinDbKeyTo_Dpapi_AlwaysStores;
        [Test]
        procedure SaveLoad_Roundtrip_PreservesProfiles_EncryptedKeys;
        [Test]
        procedure StoredKeyMaterial_Profile_ReturnsBase64Key;
    end;

    [TestFixture]
    TSettingsDbLauncherTests = class(TObject)
    public
        [Test]
        procedure ShouldShow_NeverMode_AlwaysFalse;
        [Test]
        procedure ShouldShow_AlwaysMode_EvenWithoutDatabases;
        [Test]
        procedure ShouldShow_IfMultiple_RequiresTwoKnownPaths;
        [Test]
        procedure ShouldShow_BrokenMode_TreatedAsIfMultiple;
        [Test]
        procedure Load_MissingLauncherNode_RestoresDefaultMode;
        [Test]
        procedure Load_BrokenLauncherMode_FallsBackToDefault;
        [Test]
        procedure SaveLoad_Roundtrip_PreservesLauncherMode;
    end;

    [TestFixture]
    TSettingsLocalTests = class(TObject)
    public
        [Test]
        procedure Load_MissingLocalNode_RestoresDefaults;
        [Test]
        procedure Load_BrokenLocalValues_FallBackToDefaults;
        [Test]
        procedure SaveLoad_Roundtrip_PreservesLocalOptions;
    end;

    [TestFixture]
    TSettingsFormDFMTests = class(TObject)
    public
        [Test]
        procedure CreateDestroy_LoadsDFM;
    end;

    [TestFixture]
    TSettingsFormDirtyTests = class(TObject)
    private
        FConn: TFDConnection;
        FContext: IAppContext;
        FForm: TSettingsForm;
        FNavTimer: TTimer;
        FSnapshotBefore: string;
        FSnapshotAfter: string;
        FDirtyBeforeClose: Boolean;
        procedure ExecSchema;
        procedure NavigateAndClose(Sender: TObject);
    public
        [Setup]
        procedure Setup;
        [TearDown]
        procedure TearDown;

        [Test]
        procedure NavigateCategories_NoEdits_StaysClean;
        [Test]
        procedure NavigateAfterEdit_StaysDirty;
        [Test]
        procedure ExecuteModal_NavigateCategories_NoEdits_StaysClean;
    end;

    [TestFixture]
    TSettingsRecentDatabasesTests = class(TObject)
    private
        function SettingsPath: string;
        function TempDbFile(const AName: string): string;
    public
        [Setup]
        procedure Setup;
        [TearDown]
        procedure TearDown;

        [Test]
        procedure AddRecentDatabase_InsertsFrontAndDedupes;
        [Test]
        procedure AddRecentDatabase_CapsAtLimit;
        [Test]
        procedure AddRecentDatabase_MemoryOrEmpty_Ignored;
        [Test]
        procedure RemoveRecentDatabase_RemovesPathAndProfile;
        [Test]
        procedure RemoveMissingDatabasePaths_KeepsExistingFiles;
        [Test]
        procedure RemoveMissingDatabasePaths_CleansProfileOnlyEntries;
        [Test]
        procedure GetAllDatabasePaths_MergesProfilesWithoutDuplicates;
        [Test]
        procedure SaveLoad_Roundtrip_PreservesRecents;
    end;

implementation

uses
    Common.DbCrypto,
    Common.Helpers,
    Data.Database.Security,
    Common.JsonSerializer,
    Common.VCLStyleService,
    Core.AppContext,
    FireDAC.Comp.Script,
    Tests.MarkdownImporter,
    Vcl.Controls,
    Vcl.Forms,
    System.Classes,
    System.IOUtils,
    System.JSON,
    System.NetEncoding
    ;

const
    SECRET_TEST_KEY = 'sk-live-1234567890abcdef';
    PLACEHOLDER_API_KEY = 'Paste-your-API-key-here';

// Удаление с учётом TOCTOU: между Exists и Delete файл может исчезнуть
// (внешний синк/антивирус), и DeleteFile вернёт FILE_NOT_FOUND
procedure SafeDeleteIfPresent(const APath: string);
begin
    if not TFile.Exists(APath) then
        Exit;
    try
        TFile.Delete(APath);
    except
        // Цель очистки достигнута, если файла больше нет; иначе ошибка настоящая
        on E: EInOutError do
            if TFile.Exists(APath) then
                raise;
    end;
end;

{ TSettingsDpapiTests }

procedure TSettingsDpapiTests.ProtectSecret_RoundtripsThroughUnprotect;
var
    ProtectedValue: string;
begin
    ProtectedValue := ProtectSecret(SECRET_TEST_KEY);

    Assert.IsTrue(ProtectedValue.StartsWith('dpapi:'));
    Assert.AreNotEqual(SECRET_TEST_KEY, ProtectedValue);
    Assert.AreEqual(SECRET_TEST_KEY,
        TEncoding.UTF8.GetString(UnprotectSecretToBytes(ProtectedValue)));
end;

procedure TSettingsDpapiTests.ProtectSecret_IdempotentOnProtected;
var
    First, Second: string;
begin
    First := ProtectSecret(SECRET_TEST_KEY);
    Second := ProtectSecret(First);

    Assert.AreEqual(First, Second);
end;

procedure TSettingsDpapiTests.ProtectSecret_EmptyStaysEmpty;
begin
    Assert.AreEqual('', ProtectSecret(''));
end;

procedure TSettingsDpapiTests.Unprotect_PassthroughForPlainText;
begin
    Assert.AreEqual('hello world',
        TEncoding.UTF8.GetString(UnprotectSecretToBytes('hello world')));
end;

procedure TSettingsDpapiTests.Unprotect_EmptyInput_EmptyResult;
begin
    Assert.AreEqual(0, Integer(Length(UnprotectSecretToBytes(''))));
end;

procedure TSettingsDpapiTests.IsProtectedSecret_Boundaries;
begin
    Assert.IsFalse(IsProtectedSecret(''));
    Assert.IsFalse(IsProtectedSecret('plain-key'));
    Assert.IsTrue(IsProtectedSecret('dpapi:'));
    Assert.IsTrue(IsProtectedSecret('DPAPI:AbCd'));
end;

procedure TSettingsDpapiTests.WipeSecretBytes_NilsArray;
var
    Raw: TBytes;
begin
    Raw := TBytes.Create(1, 2, 3);
    WipeSecretBytes(Raw);

    Assert.AreEqual(0, Integer(Length(Raw)));
end;

{ TSettingsManagerTests }

function TSettingsManagerTests.SettingsPath: string;
begin
    Result := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'settings.json');
end;

function TSettingsManagerTests.TemplatePath: string;
begin
    // Тестовый exe: Tests\bin\Win64\Debug -> корень репозитория на 4 уровня выше
    Result := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)),
        '..\..\..\..\Assets\ExeData\settings.template.json');
end;

procedure TSettingsManagerTests.Setup;
begin
    SafeDeleteIfPresent(SettingsPath);
    SafeDeleteIfPresent(SettingsPath + '.tmp');
    SafeDeleteIfPresent(SettingsPath + '.corrupt');
end;

procedure TSettingsManagerTests.TearDown;
begin
    SafeDeleteIfPresent(SettingsPath);
    SafeDeleteIfPresent(SettingsPath + '.tmp');
    SafeDeleteIfPresent(SettingsPath + '.corrupt');
end;

procedure TSettingsManagerTests.SaveLoad_Roundtrip_EncryptsKeys_NoPlaintext;
var
    M1, M2: ISettingsManager;
    S: TAppSettings;
    Raw, LoadedKey: string;
    Hub, SecretHub: TAIHub;
    Model, SecretModel: TAIItem;
begin
    M1 := TSettingsManager.Create;
    S := M1.Data;
    S.CurrentLanguage := 'en';

    // ApplyDefaults больше не заполняет AISettings: собираем два хаба явно
    Hub := Default(TAIHub);
    Hub.Name := 'Hub-Plain';
    Hub.URL := 'https://example.com';
    Hub.Items.Count := 1;
    Model := Default(TAIItem);
    Model.Name := 'Model-Plain';
    Model.APIKey := PLACEHOLDER_API_KEY;
    Hub.Items.Items[0] := Model;

    SecretHub := Default(TAIHub);
    SecretHub.Name := 'Hub-Secret';
    SecretHub.URL := 'https://example.com';
    SecretHub.Items.Count := 1;
    SecretModel := Default(TAIItem);
    SecretModel.Name := 'Model-Secret';
    SecretModel.APIKey := SECRET_TEST_KEY;
    SecretHub.Items.Items[0] := SecretModel;

    S.AISettings.Count := 2;
    S.AISettings.Items[0] := Hub;
    S.AISettings.Items[1] := SecretHub;

    M1.Data := S;
    M1.Save;

    // Шифрование не должно портить живые настройки: в тот же ключ AI-сервис
    // будет читать уже после Save, до перезапуска приложения
    Assert.AreEqual(SECRET_TEST_KEY,
        M1.Data.AISettings.Items[1].Items.Items[0].APIKey);
    M1 := nil;

    Assert.IsTrue(TFile.Exists(SettingsPath));
    Raw := TFile.ReadAllText(SettingsPath, TEncoding.UTF8);
    Assert.IsTrue(Raw.Contains('dpapi:'));
    Assert.IsFalse(Raw.Contains(SECRET_TEST_KEY));
    Assert.IsTrue(Raw.Contains(PLACEHOLDER_API_KEY));

    M2 := TSettingsManager.Create;
    M2.Load;
    S := M2.Data;
    Assert.AreEqual('en', S.CurrentLanguage);
    LoadedKey := S.AISettings.Items[1].Items.Items[0].APIKey;
    Assert.IsTrue(LoadedKey.StartsWith('dpapi:'));
    Assert.AreEqual(SECRET_TEST_KEY,
        TEncoding.UTF8.GetString(UnprotectSecretToBytes(LoadedKey)));
    M2 := nil;
end;

procedure TSettingsManagerTests.Save_PlaceholderStaysPlain;
var
    M: ISettingsManager;
    S: TAppSettings;
    Raw: string;
    Hub: TAIHub;
    Model: TAIItem;
begin
    M := TSettingsManager.Create;
    S := M.Data;
    Hub := Default(TAIHub);
    Hub.Name := 'Hub-Plain';
    Hub.URL := 'https://example.com';
    Hub.Items.Count := 1;
    Model := Default(TAIItem);
    Model.Name := 'Model-Plain';
    Model.APIKey := PLACEHOLDER_API_KEY;
    Hub.Items.Items[0] := Model;

    S.AISettings.Count := 1;
    S.AISettings.Items[0] := Hub;
    M.Data := S;
    M.Save;
    M := nil;

    Raw := TFile.ReadAllText(SettingsPath, TEncoding.UTF8);
    Assert.IsTrue(Raw.Contains(PLACEHOLDER_API_KEY));
    Assert.IsFalse(Raw.Contains('dpapi:'));
end;

procedure TSettingsManagerTests.Load_MissingFile_CopiesTemplate;
var
    M: ISettingsManager;
    TM: TSettingsManager;
    S: TAppSettings;
begin
    TM := TSettingsManager.Create;
    TM.TemplatePath := TemplatePath;
    M := TM;
    M.Load;
    M := nil;

    Assert.IsTrue(TFile.Exists(SettingsPath));

    TM := TSettingsManager.Create;
    TM.TemplatePath := TemplatePath;
    M := TM;
    M.Load;
    S := M.Data;
    Assert.AreEqual('ru', S.CurrentLanguage);
    Assert.AreEqual(10, S.WindowHelper.KeyPressInterval);
    Assert.AreEqual(100, S.WindowHelper.ActivationDelay);
    Assert.AreEqual(50, S.WindowHelper.SetFocusDelay);
    Assert.AreEqual(6, S.AllowedApplications.Count);
    Assert.AreEqual(2, S.AISettings.Count);
    M := nil;
end;

procedure TSettingsManagerTests.Load_MissingTemplate_UsesEmptyConfig;
var
    M: ISettingsManager;
    TM: TSettingsManager;
    S: TAppSettings;
begin
    TM := TSettingsManager.Create;
    TM.TemplatePath := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)),
        'no-such-settings-template.json');
    M := TM;
    M.Load;
    S := M.Data;

    Assert.IsFalse(TFile.Exists(SettingsPath));
    Assert.AreEqual(0, S.AllowedApplications.Count);
    Assert.AreEqual(0, S.AISettings.Count);
    Assert.AreEqual('ru', S.CurrentLanguage);
    Assert.AreEqual(10, S.WindowHelper.KeyPressInterval);
    M := nil;
end;

procedure TSettingsManagerTests.Load_NormalizesLegacyDpapi2Prefix;
var
    M: ISettingsManager;
    S: TAppSettings;
    Json: string;
    Hub: TAIHub;
    Model: TAIItem;
begin
    M := TSettingsManager.Create;
    S := M.Data;
    Hub := Default(TAIHub);
    Hub.Name := 'Hub-Legacy';
    Hub.URL := 'https://example.com';
    Hub.Items.Count := 1;
    Model := Default(TAIItem);
    Model.Name := 'Model-Legacy';
    Model.APIKey := 'dpapi2:QUJDRA==';
    Hub.Items.Items[0] := Model;

    S.AISettings.Count := 1;
    S.AISettings.Items[0] := Hub;
    Json := TJsonSerializer.ToJson<TAppSettings>(S);
    M := nil;
    TFile.WriteAllText(SettingsPath, Json, TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual('dpapi:QUJDRA==', S.AISettings.Items[0].Items.Items[0].APIKey);
    M := nil;
end;

procedure TSettingsManagerTests.Load_CorruptFile_FallsBackToDefaults;
var
    M: ISettingsManager;
    TM: TSettingsManager;
    S: TAppSettings;
begin
    TFile.WriteAllText(SettingsPath, 'not json', TEncoding.UTF8);

    TM := TSettingsManager.Create;
    TM.TemplatePath := TemplatePath;
    M := TM;
    M.Load;
    S := M.Data;

    // Битый файл сохранён в .corrupt и не перезаписан настройками
    Assert.IsTrue(TFile.Exists(SettingsPath + '.corrupt'));
    Assert.AreEqual('not json', TFile.ReadAllText(SettingsPath, TEncoding.UTF8));
    // Конфиг поднят из шаблона
    Assert.AreEqual('ru', S.CurrentLanguage);
    Assert.AreEqual(10, S.WindowHelper.KeyPressInterval);
    Assert.AreEqual(6, S.AllowedApplications.Count);
    Assert.AreEqual(2, S.AISettings.Count);
    M := nil;
end;

procedure TSettingsManagerTests.SaveLoad_Roundtrip_PreservesAutoExport;
var
    M1, M2: ISettingsManager;
    S: TAppSettings;
begin
    M1 := TSettingsManager.Create;
    S := M1.Data;
    S.AutoExportEnabled := True;
    S.AutoExportIntervalMinutes := 15;
    S.AutoExportDefined := True;
    M1.Data := S;
    M1.Save;
    M1 := nil;

    M2 := TSettingsManager.Create;
    M2.Load;
    S := M2.Data;
    Assert.AreEqual(True, S.AutoExportEnabled);
    Assert.AreEqual(15, S.AutoExportIntervalMinutes);
    Assert.AreEqual(True, S.AutoExportDefined);
    M2 := nil;
end;

procedure TSettingsManagerTests.Load_MissingAutoExportNode_RestoresDefaults;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    // Файл от версии без узла периодического экспорта
    TFile.WriteAllText(SettingsPath, '{"CurrentLanguage":"en"}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual('en', S.CurrentLanguage);
    Assert.AreEqual(True, S.AutoExportEnabled);
    Assert.AreEqual(5, S.AutoExportIntervalMinutes);
    Assert.AreEqual(True, S.AutoExportDefined);
    M := nil;
end;

procedure TSettingsManagerTests.Load_BadAutoExportInterval_FallsBackToDefault;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    TFile.WriteAllText(SettingsPath,
        '{"AutoExportEnabled":true,"AutoExportIntervalMinutes":0,"AutoExportDefined":true}',
        TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual(True, S.AutoExportEnabled);
    Assert.AreEqual(5, S.AutoExportIntervalMinutes);
    Assert.AreEqual(True, S.AutoExportDefined);
    M := nil;
end;

procedure TSettingsManagerTests.HistoryPaths_WeightsAndLimitsAreIndependent;
var
    History, ArchivePaths, RsyncPaths: TArray<THistoryItem>;
    I: Integer;
begin
    THistoryHelper.Add(History, '/shared', HISTORY_SOURCE_ARCHIVE);
    THistoryHelper.Add(History, '/shared', HISTORY_SOURCE_RSYNC);
    THistoryHelper.Add(History, '/SHARED', HISTORY_SOURCE_ARCHIVE);
    THistoryHelper.Add(History, '/shared', HISTORY_SOURCE_RSYNC);
    THistoryHelper.Add(History, '/shared', HISTORY_SOURCE_RSYNC);

    for I := 1 to 16 do
        THistoryHelper.Add(History, '/archive/' + IntToStr(I), HISTORY_SOURCE_ARCHIVE);
    RsyncPaths := THistoryHelper.FilterBySource(History, HISTORY_SOURCE_RSYNC);
    Assert.AreEqual(1, Integer(Length(RsyncPaths)));
    Assert.AreEqual(3, RsyncPaths[0].UseCount);

    for I := 1 to 16 do
        THistoryHelper.Add(History, '/rsync/' + IntToStr(I), HISTORY_SOURCE_RSYNC);
    ArchivePaths := THistoryHelper.FilterBySource(History, HISTORY_SOURCE_ARCHIVE);
    RsyncPaths := THistoryHelper.FilterBySource(History, HISTORY_SOURCE_RSYNC);
    Assert.AreEqual(30, Integer(Length(History)));
    Assert.AreEqual(15, Integer(Length(ArchivePaths)));
    Assert.AreEqual(15, Integer(Length(RsyncPaths)));
    Assert.AreEqual('/shared', ArchivePaths[0].Value);
    Assert.AreEqual(2, ArchivePaths[0].UseCount);
    Assert.AreEqual('/shared', RsyncPaths[0].Value);
    Assert.AreEqual(3, RsyncPaths[0].UseCount);
end;

procedure TSettingsManagerTests.HistoryPaths_LoadLegacyAndRoundtripSources;
var
    M: ISettingsManager;
    S: TAppSettings;
    Paths: TArray<THistoryItem>;
begin
    TFile.WriteAllText(SettingsPath,
        '{"HistoryArchivePaths":[{"Value":"/old","UseCount":7}],' +
        '"HistoryArchiveDests":[{"Value":"backup.zip","UseCount":3}]}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Paths := THistoryHelper.FilterBySource(S.HistoryArchivePaths, HISTORY_SOURCE_ARCHIVE);
    Assert.AreEqual(1, Integer(Length(Paths)));
    Assert.AreEqual('/old', Paths[0].Value);
    Assert.AreEqual(7, Paths[0].UseCount);
    Paths := THistoryHelper.FilterBySource(S.HistoryArchivePaths, HISTORY_SOURCE_RSYNC);
    Assert.AreEqual(0, Integer(Length(Paths)));

    THistoryHelper.Add(S.HistoryArchivePaths, '/old', HISTORY_SOURCE_RSYNC);
    THistoryHelper.Add(S.HistoryArchiveDests, 'BACKUP.ZIP');
    M.Data := S;
    M.Save;
    M := nil;

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Paths := THistoryHelper.FilterBySource(S.HistoryArchivePaths, HISTORY_SOURCE_ARCHIVE);
    Assert.AreEqual(1, Integer(Length(Paths)));
    Assert.AreEqual('/old', Paths[0].Value);
    Assert.AreEqual(7, Paths[0].UseCount);
    Paths := THistoryHelper.FilterBySource(S.HistoryArchivePaths, HISTORY_SOURCE_RSYNC);
    Assert.AreEqual(1, Integer(Length(Paths)));
    Assert.AreEqual('/old', Paths[0].Value);
    Assert.AreEqual(1, Paths[0].UseCount);
    Assert.AreEqual(1, Integer(Length(S.HistoryArchiveDests)));
    Assert.AreEqual('backup.zip', S.HistoryArchiveDests[0].Value);
    Assert.AreEqual(4, S.HistoryArchiveDests[0].UseCount);
end;

procedure TSettingsManagerTests.Template_ContainsLocalDefaults;
var
    Root: TJSONObject;
    Local: TJSONObject;
begin
    Root := TJSONObject.ParseJSONValue(
        TFile.ReadAllText(TemplatePath, TEncoding.UTF8)) as TJSONObject;
    try
        Assert.IsNotNull(Root.GetValue('Local'));
        Assert.IsTrue(Root.GetValue('Local') is TJSONObject);
        Local := Root.GetValue('Local') as TJSONObject;
        Assert.AreEqual(DEFAULT_LOCAL_TIMEOUT_MS, Local.GetValue<Integer>('TimeoutMs'));
        Assert.AreEqual(DEFAULT_LOCAL_MAX_OUTPUT_BYTES,
            Local.GetValue<Integer>('MaxOutputBytes'));
        Assert.AreEqual(LOCAL_MODE_STDOUT, Local.GetValue<string>('Mode'));
        Assert.IsTrue(Local.GetValue<Boolean>('Defined'));
    finally
        Root.Free;
    end;
end;

procedure TSettingsManagerTests.Load_InvalidAllowedApplications_DropsInvalidItems;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    TFile.WriteAllText(SettingsPath,
        '{"CurrentLanguage":"en","AllowedApplications":{"Items":[' +
        '{"ExeName":"","Enabled":true},' +
        '{"ExeName":"bad.exe","Enabled":true,"TitleIncludeRegex":"["},' +
        '{"ExeName":"good.exe","Enabled":true,"WindowClasses":["","GoodClass"]}' +
        ']}}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;

    // Элемент с пустым ExeName отброшен; bad.exe оставлен, но битый regex очищен
    Assert.AreEqual(2, S.AllowedApplications.Count);
    Assert.AreEqual('bad.exe', S.AllowedApplications.Items[0].ExeName);
    Assert.AreEqual('', S.AllowedApplications.Items[0].TitleIncludeRegex);
    Assert.AreEqual('good.exe', S.AllowedApplications.Items[1].ExeName);
    Assert.AreEqual(1, Integer(Length(S.AllowedApplications.Items[1].WindowClasses)));
    Assert.AreEqual('GoodClass', S.AllowedApplications.Items[1].WindowClasses[0]);
    M := nil;
end;

procedure TSettingsManagerTests.SaveLoad_Roundtrip_PreservesAllowedApplications;
var
    M1, M2: ISettingsManager;
    S: TAppSettings;
    I: Integer;
    App: TAllowedApplicationsItem;
begin
    M1 := TSettingsManager.Create;
    S := M1.Data;
    S.AllowedApplications.Count := 7;
    for I := 0 to 6 do
    begin
        App := Default(TAllowedApplicationsItem);
        App.ExeName := 'custom' + IntToStr(I + 1) + '.exe';
        App.Enabled := True;
        if I = 0 then
        begin
            App.TitleIncludeRegex := '^ssh';
            SetLength(App.WindowClasses, 2);
            App.WindowClasses[0] := 'ClassA';
            App.WindowClasses[1] := 'ClassB';
        end;
        S.AllowedApplications.Items[I] := App;
    end;
    M1.Data := S;
    M1.Save;
    M1 := nil;

    M2 := TSettingsManager.Create;
    M2.Load;
    S := M2.Data;
    Assert.AreEqual(7, S.AllowedApplications.Count);
    Assert.AreEqual('custom1.exe', S.AllowedApplications.Items[0].ExeName);
    Assert.AreEqual('^ssh', S.AllowedApplications.Items[0].TitleIncludeRegex);
    Assert.AreEqual(2, Integer(Length(S.AllowedApplications.Items[0].WindowClasses)));
    Assert.AreEqual('ClassA', S.AllowedApplications.Items[0].WindowClasses[0]);
    Assert.AreEqual('ClassB', S.AllowedApplications.Items[0].WindowClasses[1]);
    Assert.AreEqual('custom7.exe', S.AllowedApplications.Items[6].ExeName);
    M2 := nil;
end;

procedure TSettingsManagerTests.SaveLoad_Roundtrip_PreservesGlobalDenyRules;
var
    M1, M2: ISettingsManager;
    S: TAppSettings;
    Rule: TGlobalTitleDenyRule;
begin
    M1 := TSettingsManager.Create;
    S := M1.Data;
    S.GlobalTitleDenyRules.Count := 2;

    Rule := Default(TGlobalTitleDenyRule);
    Rule.Name := 'Prod Servers';
    Rule.Pattern := 'prod-\d+';
    Rule.CaseSensitive := True;
    Rule.Enabled := True;
    S.GlobalTitleDenyRules.Items[0] := Rule;

    Rule := Default(TGlobalTitleDenyRule);
    Rule.Name := 'Legacy';
    Rule.Pattern := 'legacy';
    Rule.CaseSensitive := False;
    Rule.Enabled := False;
    S.GlobalTitleDenyRules.Items[1] := Rule;

    M1.Data := S;
    M1.Save;
    M1 := nil;

    M2 := TSettingsManager.Create;
    M2.Load;
    S := M2.Data;
    Assert.AreEqual(2, S.GlobalTitleDenyRules.Count);
    Assert.AreEqual('Prod Servers', S.GlobalTitleDenyRules.Items[0].Name);
    Assert.AreEqual('prod-\d+', S.GlobalTitleDenyRules.Items[0].Pattern);
    Assert.IsTrue(S.GlobalTitleDenyRules.Items[0].CaseSensitive);
    Assert.IsTrue(S.GlobalTitleDenyRules.Items[0].Enabled);
    Assert.AreEqual('Legacy', S.GlobalTitleDenyRules.Items[1].Name);
    Assert.AreEqual('legacy', S.GlobalTitleDenyRules.Items[1].Pattern);
    Assert.IsFalse(S.GlobalTitleDenyRules.Items[1].CaseSensitive);
    Assert.IsFalse(S.GlobalTitleDenyRules.Items[1].Enabled);
    M2 := nil;
end;

procedure TSettingsManagerTests.Load_InvalidGlobalDenyRules_DropsBadPatterns;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    // Пустой Pattern и битый regex отбрасываются целиком: правило,
    // которое не может сработать, не имеет права выглядеть активным
    TFile.WriteAllText(SettingsPath,
        '{"CurrentLanguage":"en","GlobalTitleDenyRules":{"Items":[' +
        '{"Name":"","Pattern":"   ","CaseSensitive":false,"Enabled":true},' +
        '{"Name":"Bad","Pattern":"[","CaseSensitive":false,"Enabled":true},' +
        '{"Name":"  Prod  ","Pattern":"prod-\\d+","CaseSensitive":true,"Enabled":true}' +
        ']}}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;

    Assert.AreEqual(1, S.GlobalTitleDenyRules.Count);
    Assert.AreEqual('Prod', S.GlobalTitleDenyRules.Items[0].Name);
    Assert.AreEqual('prod-\d+', S.GlobalTitleDenyRules.Items[0].Pattern);
    Assert.IsTrue(S.GlobalTitleDenyRules.Items[0].CaseSensitive);
    Assert.IsTrue(S.GlobalTitleDenyRules.Items[0].Enabled);
    M := nil;
end;

procedure TSettingsManagerTests.Load_MissingGlobalDenyNode_RestoresEmpty;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    // Файл от версии без deny-набора: список остаётся пустым
    TFile.WriteAllText(SettingsPath, '{"CurrentLanguage":"en"}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual(0, S.GlobalTitleDenyRules.Count);
    M := nil;
end;

{ TSettingsDbSecurityTests }

function TSettingsDbSecurityTests.SettingsPath: string;
begin
    Result := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'settings.json');
end;

procedure TSettingsDbSecurityTests.Setup;
begin
    SafeDeleteIfPresent(SettingsPath);
    SafeDeleteIfPresent(SettingsPath + '.tmp');
end;

procedure TSettingsDbSecurityTests.TearDown;
begin
    SafeDeleteIfPresent(SettingsPath);
    SafeDeleteIfPresent(SettingsPath + '.tmp');
end;

procedure TSettingsDbSecurityTests.SaveLoad_Roundtrip_PreservesDbSecurity;
var
    M: ISettingsManager;
    S: TAppSettings;
    LoadedKey: string;
begin
    M := TSettingsManager.Create;
    S := M.Data;
    S.Db.Encryption := DB_ENCRYPTION_AES256;
    S.Db.KeyMode := DB_KEYMODE_PASSPHRASE;
    S.Db.Key := 'c2VjcmV0a2V5YmFzZTY0';
    S.Db.Salt := 'c2FsdHNhbHRzYWx0c2FsdA==';
    S.Db.RememberKey := True;
    S.Db.FirstRunPromptDone := True;
    M.Data := S;
    M.Save;
    M := nil;

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual(DB_ENCRYPTION_AES256, S.Db.Encryption);
    Assert.AreEqual(DB_KEYMODE_PASSPHRASE, S.Db.KeyMode);
    LoadedKey := S.Db.Key;
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0',
        TEncoding.UTF8.GetString(UnprotectSecretToBytes(LoadedKey)));
    Assert.AreEqual('c2FsdHNhbHRzYWx0c2FsdA==', S.Db.Salt);
    Assert.IsTrue(S.Db.RememberKey);
    Assert.IsTrue(S.Db.FirstRunPromptDone);
    M := nil;
end;

procedure TSettingsDbSecurityTests.Save_DbKeyStoredAsDpapiBlob_NoPlaintext;
var
    M: ISettingsManager;
    S: TAppSettings;
    Raw: string;
begin
    M := TSettingsManager.Create;
    S := M.Data;
    S.Db.Encryption := DB_ENCRYPTION_AES256;
    S.Db.Key := 'c2VjcmV0a2V5YmFzZTY0';
    M.Data := S;
    M.Save;
    M := nil;

    Raw := TFile.ReadAllText(SettingsPath, TEncoding.UTF8);
    Assert.IsTrue(Raw.Contains('dpapi:'));
    Assert.IsFalse(Raw.Contains('c2VjcmV0a2V5YmFzZTY0'));
end;

procedure TSettingsDbSecurityTests.Load_MissingDbNode_RestoresDefaults;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    // Файл от версии без узла Db
    TFile.WriteAllText(SettingsPath, '{"CurrentLanguage":"en"}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual('en', S.CurrentLanguage);
    Assert.AreEqual(DB_ENCRYPTION_NONE, S.Db.Encryption);
    Assert.AreEqual(DB_KEYMODE_DPAPI, S.Db.KeyMode);
    Assert.AreEqual('', S.Db.Key);
    Assert.AreEqual('', S.Db.Salt);
    Assert.IsFalse(S.Db.RememberKey);
    Assert.IsFalse(S.Db.FirstRunPromptDone);
    Assert.IsTrue(S.Db.DbDefined);
    M := nil;
end;

procedure TSettingsDbSecurityTests.Load_InvalidDbModes_FallBackToDefaults;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    TFile.WriteAllText(SettingsPath,
        '{"Db":{"Encryption":"rot13","KeyMode":"magic","Key":"zzz"}}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual(DB_ENCRYPTION_NONE, S.Db.Encryption);
    Assert.AreEqual(DB_KEYMODE_DPAPI, S.Db.KeyMode);
    M := nil;
end;

procedure TSettingsDbSecurityTests.Load_PassphraseNotRemembered_StaleKeyCleared;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    // Ключ остался на диске от сессии с «запомнить», RememberKey снят -
    // при загрузке он затирается: фраза запрашивается при старте заново
    TFile.WriteAllText(SettingsPath,
        '{"Db":{"Encryption":"aes256","KeyMode":"passphrase",' +
        '"Key":"zzz","RememberKey":false}}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual('', S.Db.Key);
    Assert.IsFalse(S.Db.RememberKey);
    M := nil;
end;

procedure TSettingsDbSecurityTests.StoredKeyMaterial_DpapiBlob_ReturnsBase64Key;
var
    Db: TDbSecuritySettings;
    I: Integer;
    Key: string;
    Raw: TBytes;
begin
    // Регрессия NOTADB при старте: ключ на диске - DPAPI-блоб над
    // base64-строкой. Материал ключа обязан декодировать строку до
    // сырых 32 байт и вернуть ту же строку: если вернётся '', открытие
    // зашифрованной БД пойдёт без Password и упадёт с file is not a
    // database (PASSPHRASE + RememberKey + Key)
    SetLength(Raw, DB_KEY_BYTES);
    for I := 0 to High(Raw) do
        Raw[I] := Byte($A0 + I);
    Key := TNetEncoding.Base64.EncodeBytesToString(Raw);

    Db := Default(TDbSecuritySettings);
    Db.Key := ProtectSecret(Key);
    Assert.AreEqual(Key, DbStoredKeyMaterial(Db));
end;

procedure TSettingsDbSecurityTests.StoredKeyMaterial_PlainBase64_ReturnsSameKey;
var
    Db: TDbSecuritySettings;
    I: Integer;
    Key: string;
    Raw: TBytes;
begin
    // В памяти ключ лежит открытой base64-строкой (например, сразу после
    // включения шифрования до Save) - тот же контракт, без DPAPI-обёртки
    SetLength(Raw, DB_KEY_BYTES);
    for I := 0 to High(Raw) do
        Raw[I] := Byte($11 * I);
    Key := TNetEncoding.Base64.EncodeBytesToString(Raw);

    Db := Default(TDbSecuritySettings);
    Db.Key := Key;
    Assert.AreEqual(Key, DbStoredKeyMaterial(Db));
end;

procedure TSettingsDbSecurityTests.StoredKeyMaterial_GarbageOrWrongLength_ReturnsEmpty;
var
    Db: TDbSecuritySettings;
begin
    Db := Default(TDbSecuritySettings);

    // Пустой ключ
    Db.Key := '';
    Assert.AreEqual('', DbStoredKeyMaterial(Db));

    // base64 не от 32 байт (битая/чужая запись) - material пуст
    Db.Key := TNetEncoding.Base64.EncodeBytesToString(TEncoding.UTF8.GetBytes('short-key'));
    Assert.AreEqual('', DbStoredKeyMaterial(Db));

    // DPAPI-блоб над не-base64-строкой
    Db.Key := ProtectSecret('not a base64 key at all!');
    Assert.AreEqual('', DbStoredKeyMaterial(Db));

    // Битый блоб под валидным префиксом
    Db.Key := 'dpapi:' + TNetEncoding.Base64.EncodeBytesToString(
        TEncoding.UTF8.GetBytes('not a dpapi blob'));
    Assert.AreEqual('', DbStoredKeyMaterial(Db));
end;

procedure TSettingsDbSecurityTests.ClearUnrememberedDbKey_OnlyPassphraseWithoutRemember;
var
    S: TAppSettings;
begin
    // Инвариант passphrase без «запомнить»: ключ не хранится нигде,
    // включая копию настроек в памяти
    S := Default(TAppSettings);
    S.Db.Encryption := DB_ENCRYPTION_AES256;
    S.Db.KeyMode := DB_KEYMODE_PASSPHRASE;
    S.Db.Key := 'c2VjcmV0a2V5YmFzZTY0';
    S.Db.RememberKey := False;
    ClearUnrememberedDbKey(S);
    Assert.AreEqual('', S.Db.Key);

    // С «запомнить» ключ сохраняется (далее шифруется EncryptDbKey)
    S.Db.Key := 'c2VjcmV0a2V5YmFzZTY0';
    S.Db.RememberKey := True;
    ClearUnrememberedDbKey(S);
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0', S.Db.Key);

    // DPAPI-режим инварианту не подчиняется
    S.Db.KeyMode := DB_KEYMODE_DPAPI;
    S.Db.RememberKey := False;
    ClearUnrememberedDbKey(S);
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0', S.Db.Key);
end;

procedure TSettingsDbSecurityTests.PinDbKey_Passphrase_ForcedAlwaysRemembers;
var
    S: TAppSettings;
begin
    // Явное «запомнить сейчас»: ключ закрепляется даже при выключенной
    // галке запоминания
    S := Default(TAppSettings);
    S.Db.KeyMode := DB_KEYMODE_PASSPHRASE;
    S.Db.RememberKey := False;
    S.Db.Key := '';
    PinDbKey(S, 'c2VjcmV0a2V5YmFzZTY0', True);
    Assert.AreEqual(True, S.Db.DbDefined);
    Assert.AreEqual(DB_ENCRYPTION_AES256, S.Db.Encryption);
    Assert.AreEqual(True, S.Db.RememberKey);
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0', S.Db.Key);
end;

procedure TSettingsDbSecurityTests.PinDbKey_Passphrase_NoForce_RespectsRememberFlag;
var
    S: TAppSettings;
begin
    // Обычное открытие без галки: ключ в настройках не появляется
    S := Default(TAppSettings);
    S.Db.KeyMode := DB_KEYMODE_PASSPHRASE;
    S.Db.RememberKey := False;
    PinDbKey(S, 'c2VjcmV0a2V5YmFzZTY0', False);
    Assert.AreEqual(True, S.Db.DbDefined);
    Assert.AreEqual(DB_ENCRYPTION_AES256, S.Db.Encryption);
    Assert.AreEqual(False, S.Db.RememberKey);
    Assert.AreEqual('', S.Db.Key);

    // С ранее включённой галкой ключ сохраняется
    S.Db.RememberKey := True;
    PinDbKey(S, 'c2VjcmV0a2V5YmFzZTY0', False);
    Assert.AreEqual(True, S.Db.RememberKey);
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0', S.Db.Key);
end;

procedure TSettingsDbSecurityTests.PinDbKey_Dpapi_RebindsKeyToLocalMachine;
var
    S: TAppSettings;
begin
    // Диалоговый ключ при DPAPI-режиме: настройки целиком переводятся
    // на новый машинно-привязанный ключ
    S := Default(TAppSettings);
    S.Db.KeyMode := DB_KEYMODE_DPAPI;
    S.Db.Salt := 'oldsaltb64';
    S.Db.RememberKey := False;
    S.Db.Key := 'c3RhbGVrZXliYXNlNjQ';
    PinDbKey(S, 'c2VjcmV0a2V5YmFzZTY0', False);
    Assert.AreEqual(DB_KEYMODE_DPAPI, S.Db.KeyMode);
    Assert.AreEqual('', S.Db.Salt);
    Assert.AreEqual(True, S.Db.RememberKey);
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0', S.Db.Key);
    Assert.AreEqual(True, S.Db.DbDefined);
    Assert.AreEqual(DB_ENCRYPTION_AES256, S.Db.Encryption);
end;

procedure TSettingsDbSecurityTests.ClearUnrememberedDbKey_SweepsUnrememberedProfiles;
var
    S: TAppSettings;
    P: TDbSecurityProfile;
begin
    // Инвариант passphrase без «запомнить» действует и на профили баз:
    // ключ затирается только у passphrase-профиля без галки запоминания
    S := Default(TAppSettings);

    P := Default(TDbSecurityProfile);
    P.Path := NormalizeDbProfilePath('C:\db\a.sqlite');
    P.KeyMode := DB_KEYMODE_PASSPHRASE;
    P.RememberKey := False;
    P.Key := 'c2VjcmV0a2V5YmFzZTY0';
    SaveDbProfile(S, P);

    P := Default(TDbSecurityProfile);
    P.Path := NormalizeDbProfilePath('C:\db\b.sqlite');
    P.KeyMode := DB_KEYMODE_PASSPHRASE;
    P.RememberKey := True;
    P.Key := 'c2VjcmV0a2V5YmFzZTY0';
    SaveDbProfile(S, P);

    P := Default(TDbSecurityProfile);
    P.Path := NormalizeDbProfilePath('C:\db\c.sqlite');
    P.KeyMode := DB_KEYMODE_DPAPI;
    P.RememberKey := False;
    P.Key := 'c2VjcmV0a2V5YmFzZTY0';
    SaveDbProfile(S, P);

    ClearUnrememberedDbKey(S);
    Assert.AreEqual('', GetDbProfile(S, 'C:\db\a.sqlite').Key);
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0', GetDbProfile(S, 'C:\db\b.sqlite').Key);
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0', GetDbProfile(S, 'C:\db\c.sqlite').Key);
end;

procedure TSettingsDbSecurityTests.NormalizeDbProfilePath_NormalizesCaseAndSpecial;
begin
    Assert.AreEqual('', NormalizeDbProfilePath(''));
    Assert.AreEqual('', NormalizeDbProfilePath(':memory:'));
    Assert.AreEqual('', NormalizeDbProfilePath(':MEMORY:'));
    Assert.AreEqual(NormalizeDbProfilePath('C:\DB\A.sqlite'),
        NormalizeDbProfilePath('c:\db\a.sqlite'));
    Assert.IsTrue(NormalizeDbProfilePath('a.sqlite')
        .EndsWith('a.sqlite'));
end;

procedure TSettingsDbSecurityTests.FindDbProfile_MatchesCaseInsensitively;
var
    S: TAppSettings;
    P: TDbSecurityProfile;
begin
    S := Default(TAppSettings);
    P := Default(TDbSecurityProfile);
    P.Path := NormalizeDbProfilePath('C:\db\a.sqlite');
    P.KeyMode := DB_KEYMODE_DPAPI;
    SaveDbProfile(S, P);

    Assert.AreEqual(0, FindDbProfileIndex(S, 'c:\DB\A.SQLITE'));
    Assert.AreEqual(-1, FindDbProfileIndex(S, 'C:\db\other.sqlite'));
    Assert.AreEqual(-1, FindDbProfileIndex(S, ':memory:'));
end;

procedure TSettingsDbSecurityTests.SaveDbProfile_UpsertsByPath;
var
    S: TAppSettings;
    P: TDbSecurityProfile;
begin
    S := Default(TAppSettings);
    P := Default(TDbSecurityProfile);
    P.Path := NormalizeDbProfilePath('C:\db\a.sqlite');
    P.KeyMode := DB_KEYMODE_PASSPHRASE;
    P.Salt := 'c2FsdHNhbHRzYWx0c2FsdA==';
    P.RememberKey := True;
    P.Key := 'c2VjcmV0a2V5YmFzZTY0';
    SaveDbProfile(S, P);
    SaveDbProfile(S, P);

    // Второе сохранение по тому же пути обновляет запись, а не дублирует
    Assert.AreEqual(1, S.DbProfiles.Count);
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0', GetDbProfile(S, 'C:\db\a.sqlite').Key);
end;

procedure TSettingsDbSecurityTests.DeleteDbProfile_RemovesOnlyTarget;
var
    S: TAppSettings;
    P: TDbSecurityProfile;
begin
    S := Default(TAppSettings);
    P := Default(TDbSecurityProfile);
    P.Path := NormalizeDbProfilePath('C:\db\a.sqlite');
    SaveDbProfile(S, P);
    P := Default(TDbSecurityProfile);
    P.Path := NormalizeDbProfilePath('C:\db\b.sqlite');
    SaveDbProfile(S, P);

    DeleteDbProfile(S, 'C:\DB\A.SQLITE');
    Assert.AreEqual(1, S.DbProfiles.Count);
    Assert.AreEqual(-1, FindDbProfileIndex(S, 'C:\db\a.sqlite'));
    Assert.AreEqual(0, FindDbProfileIndex(S, 'C:\db\b.sqlite'));
end;

procedure TSettingsDbSecurityTests.GetDbProfile_MissingReturnsDpapiDefault;
var
    S: TAppSettings;
    P: TDbSecurityProfile;
begin
    S := Default(TAppSettings);
    P := GetDbProfile(S, 'C:\db\nope.sqlite');
    Assert.AreEqual(DB_KEYMODE_DPAPI, P.KeyMode);
    Assert.AreEqual('', P.Key);
    Assert.AreEqual('', P.Salt);
    Assert.IsFalse(P.RememberKey);
end;

procedure TSettingsDbSecurityTests.PinDbKeyTo_CreatesProfile_AndRespectsRememberFlag;
var
    S: TAppSettings;
    P: TDbSecurityProfile;
begin
    // Диалоговый ключ закрепляется в профиле базы; без галки запоминания
    // passphrase-ключ в профиле не остаётся
    S := Default(TAppSettings);

    P := GetDbProfile(S, 'C:\db\a.sqlite');
    P.KeyMode := DB_KEYMODE_PASSPHRASE;
    P.Salt := 'c2FsdHNhbHRzYWx0c2FsdA==';
    SaveDbProfile(S, P);

    PinDbKeyTo(S, 'C:\db\a.sqlite', 'c2VjcmV0a2V5YmFzZTY0', False);
    P := GetDbProfile(S, 'c:\DB\A.sqlite');
    Assert.AreEqual(DB_KEYMODE_PASSPHRASE, P.KeyMode);
    Assert.IsFalse(P.RememberKey);
    Assert.AreEqual('', P.Key);

    P.RememberKey := True;
    SaveDbProfile(S, P);
    PinDbKeyTo(S, 'C:\db\a.sqlite', 'c2VjcmV0a2V5YmFzZTY0', False);
    P := GetDbProfile(S, 'C:\db\a.sqlite');
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0', P.Key);
end;

procedure TSettingsDbSecurityTests.PinDbKeyTo_Dpapi_AlwaysStores;
var
    S: TAppSettings;
    P: TDbSecurityProfile;
begin
    // DPAPI-ключ хранится всегда, режим перепривязывается к этой машине
    S := Default(TAppSettings);
    PinDbKeyTo(S, 'C:\db\a.sqlite', 'c2VjcmV0a2V5YmFzZTY0', False);
    P := GetDbProfile(S, 'C:\db\a.sqlite');
    Assert.AreEqual(DB_KEYMODE_DPAPI, P.KeyMode);
    Assert.AreEqual('', P.Salt);
    Assert.IsTrue(P.RememberKey);
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0', P.Key);
end;

procedure TSettingsDbSecurityTests.SaveLoad_Roundtrip_PreservesProfiles_EncryptedKeys;
var
    M: ISettingsManager;
    S: TAppSettings;
    P: TDbSecurityProfile;
    Raw: string;
begin
    M := TSettingsManager.Create;
    S := M.Data;
    P := Default(TDbSecurityProfile);
    P.Path := NormalizeDbProfilePath('C:\db\a.sqlite');
    P.KeyMode := DB_KEYMODE_PASSPHRASE;
    P.Salt := 'c2FsdHNhbHRzYWx0c2FsdA==';
    P.RememberKey := True;
    P.Key := 'c2VjcmV0a2V5YmFzZTY0';
    SaveDbProfile(S, P);
    P := Default(TDbSecurityProfile);
    P.Path := NormalizeDbProfilePath('C:\db\b.sqlite');
    P.KeyMode := DB_KEYMODE_PASSPHRASE;
    P.RememberKey := False;
    P.Key := 'c2VjcmV0a2V5YmFzZTY0';
    SaveDbProfile(S, P);
    M.Data := S;
    M.Save;
    M := nil;

    // На диске ключей в открытом виде быть не должно; профиль без галки
    // запоминания не сохраняет ключ вовсе
    Raw := TFile.ReadAllText(SettingsPath, TEncoding.UTF8);
    Assert.IsFalse(Raw.Contains('c2VjcmV0a2V5YmFzZTY0'));

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual(2, S.DbProfiles.Count);
    P := GetDbProfile(S, 'C:\db\a.sqlite');
    Assert.AreEqual(DB_KEYMODE_PASSPHRASE, P.KeyMode);
    Assert.AreEqual('c2FsdHNhbHRzYWx0c2FsdA==', P.Salt);
    Assert.AreEqual('c2VjcmV0a2V5YmFzZTY0',
        TEncoding.UTF8.GetString(UnprotectSecretToBytes(P.Key)));
    P := GetDbProfile(S, 'C:\db\b.sqlite');
    Assert.AreEqual('', P.Key);
    M := nil;
end;

procedure TSettingsDbSecurityTests.StoredKeyMaterial_Profile_ReturnsBase64Key;
var
    P: TDbSecurityProfile;
begin
    // Профильный оверлоад разбирает тот же формат блоба, что и глобальный:
    // DPAPI-обёртка и открытая base64-строка в памяти
    P := Default(TDbSecurityProfile);
    P.Key := 'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=';
    Assert.AreEqual('AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
        DbStoredKeyMaterial(P));

    P.Key := ProtectSecret('AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=');
    Assert.AreEqual('AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=',
        DbStoredKeyMaterial(P));

    P.Key := '';
    Assert.AreEqual('', DbStoredKeyMaterial(P));
    P.Key := 'zzz';
    Assert.AreEqual('', DbStoredKeyMaterial(P));
end;

{ TSettingsDbLauncherTests }

procedure TSettingsDbLauncherTests.ShouldShow_NeverMode_AlwaysFalse;
var
    S: TAppSettings;
begin
    S := Default(TAppSettings);
    S.DbLauncherShowMode := LAUNCHER_SHOW_NEVER;
    AddRecentDatabase(S, 'C:\db\a.sqlite');
    AddRecentDatabase(S, 'C:\db\b.sqlite');
    Assert.IsFalse(ShouldShowDbLauncher(S));
end;

procedure TSettingsDbLauncherTests.ShouldShow_AlwaysMode_EvenWithoutDatabases;
var
    S: TAppSettings;
begin
    S := Default(TAppSettings);
    S.DbLauncherShowMode := LAUNCHER_SHOW_ALWAYS;
    Assert.IsTrue(ShouldShowDbLauncher(S));
end;

procedure TSettingsDbLauncherTests.ShouldShow_IfMultiple_RequiresTwoKnownPaths;
var
    S: TAppSettings;
begin
    S := Default(TAppSettings);
    S.DbLauncherShowMode := LAUNCHER_SHOW_IF_MULTIPLE;
    // Ни недавних, ни профилей - плитки не показываем
    Assert.IsFalse(ShouldShowDbLauncher(S));
    // Одна база - выбор не из чего делать
    AddRecentDatabase(S, 'C:\db\a.sqlite');
    Assert.IsFalse(ShouldShowDbLauncher(S));
    // Вторая известная база появляется через профиль шифрования
    SaveDbProfile(S, GetDbProfile(S, 'C:\db\b.sqlite'));
    Assert.IsTrue(ShouldShowDbLauncher(S));
end;

procedure TSettingsDbLauncherTests.ShouldShow_BrokenMode_TreatedAsIfMultiple;
var
    S: TAppSettings;
begin
    S := Default(TAppSettings);
    S.DbLauncherShowMode := 'sometimes';
    Assert.IsFalse(ShouldShowDbLauncher(S));
    AddRecentDatabase(S, 'C:\db\a.sqlite');
    AddRecentDatabase(S, 'C:\db\b.sqlite');
    Assert.IsTrue(ShouldShowDbLauncher(S));
end;

procedure TSettingsDbLauncherTests.Load_MissingLauncherNode_RestoresDefaultMode;
var
    M: ISettingsManager;
    S: TAppSettings;
    Path: string;
begin
    // Файл от версии без узла лаунчера
    Path := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'settings.json');
    SafeDeleteIfPresent(Path);
    TFile.WriteAllText(Path, '{"CurrentLanguage":"en"}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual(LAUNCHER_SHOW_IF_MULTIPLE, S.DbLauncherShowMode);
    Assert.IsTrue(S.DbLauncherDefined);
    M := nil;
end;

procedure TSettingsDbLauncherTests.Load_BrokenLauncherMode_FallsBackToDefault;
var
    M: ISettingsManager;
    S: TAppSettings;
    Path: string;
begin
    Path := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'settings.json');
    SafeDeleteIfPresent(Path);
    TFile.WriteAllText(Path,
        '{"DbLauncherShowMode":"sometimes","DbLauncherDefined":true}',
        TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual(LAUNCHER_SHOW_IF_MULTIPLE, S.DbLauncherShowMode);
    M := nil;
end;

procedure TSettingsDbLauncherTests.SaveLoad_Roundtrip_PreservesLauncherMode;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    M := TSettingsManager.Create;
    S := M.Data;
    S.DbLauncherShowMode := LAUNCHER_SHOW_ALWAYS;
    S.DbLauncherDefined := True;
    M.Data := S;
    M.Save;
    M := nil;

    M := TSettingsManager.Create;
    M.Load;
    Assert.AreEqual(LAUNCHER_SHOW_ALWAYS, M.Data.DbLauncherShowMode);
    M := nil;
end;

{ TSettingsLocalTests }

procedure TSettingsLocalTests.Load_MissingLocalNode_RestoresDefaults;
var
    M: ISettingsManager;
    S: TAppSettings;
    Path: string;
begin
    Path := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'settings.json');
    SafeDeleteIfPresent(Path);
    TFile.WriteAllText(Path, '{"CurrentLanguage":"en"}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.IsTrue(S.Local.Defined);
    Assert.AreEqual(DEFAULT_LOCAL_TIMEOUT_MS, S.Local.TimeoutMs);
    Assert.AreEqual(DEFAULT_LOCAL_MAX_OUTPUT_BYTES, S.Local.MaxOutputBytes);
    Assert.AreEqual(LOCAL_MODE_STDOUT, S.Local.Mode);
    M := nil;
end;

procedure TSettingsLocalTests.Load_BrokenLocalValues_FallBackToDefaults;
var
    M: ISettingsManager;
    S: TAppSettings;
    Path: string;
begin
    Path := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'settings.json');
    SafeDeleteIfPresent(Path);
    TFile.WriteAllText(Path, '{"Local":{"TimeoutMs":1,"MaxOutputBytes":99999999,' +
        '"Mode":"sometimes","Defined":true}}', TEncoding.UTF8);

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual(DEFAULT_LOCAL_TIMEOUT_MS, S.Local.TimeoutMs);
    Assert.AreEqual(DEFAULT_LOCAL_MAX_OUTPUT_BYTES, S.Local.MaxOutputBytes);
    Assert.AreEqual(LOCAL_MODE_STDOUT, S.Local.Mode);
    M := nil;
end;

procedure TSettingsLocalTests.SaveLoad_Roundtrip_PreservesLocalOptions;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    M := TSettingsManager.Create;
    S := M.Data;
    S.Local.TimeoutMs := 5000;
    S.Local.MaxOutputBytes := 131072;
    S.Local.Mode := LOCAL_MODE_STDERR;
    S.Local.Defined := True;
    M.Data := S;
    M.Save;
    M := nil;

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual(5000, S.Local.TimeoutMs);
    Assert.AreEqual(131072, S.Local.MaxOutputBytes);
    Assert.AreEqual(LOCAL_MODE_STDERR, S.Local.Mode);
    M := nil;
end;

{ TSettingsFormDFMTests }

procedure TSettingsFormDFMTests.CreateDestroy_LoadsDFM;
var
    Form: TSettingsForm;
begin
    Form := TSettingsForm.Create(nil);
    try
        Assert.IsNotNull(Form.lvNav);
        Assert.AreEqual(7, Form.pcSettings.PageCount);
    finally
        Form.Free;
    end;
end;

{ TSettingsFormDirtyTests }

procedure TSettingsFormDirtyTests.ExecSchema;
var
    Dir, Path: string;
    Script: TFDScript;
begin
    Dir := TPath.GetDirectoryName(ParamStr(0));
    repeat
        Path := TPath.Combine(Dir, TPath.Combine('Database', 'Schema', '000_schema_init.sql'));
        if TFile.Exists(Path) then
            Break;
        Dir := TPath.GetDirectoryName(Dir);
    until Dir = '';
    Assert.IsTrue(TFile.Exists(Path), 'Database schema not found: ' + Path);

    Script := TFDScript.Create(nil);
    try
        Script.Connection := FConn;
        Script.SQLScripts.Add.SQL.Text := TFile.ReadAllText(Path, TEncoding.UTF8);
        Script.ExecuteAll;
    finally
        Script.Free;
    end;
end;

procedure TSettingsFormDirtyTests.Setup;
var
    Styles: TStringList;
    S: TAppSettings;
begin
    FConn := TFDConnection.Create(nil);
    FConn.Params.Add('DriverID=SQLite');
    FConn.Params.Add('Database=:memory:');
    FConn.Connected := True;
    FConn.ExecSQL('PRAGMA foreign_keys = ON');
    ExecSchema;

    FContext := TAppContext.Create(TTestDatabaseManager.Create, FConn,
        TTestSettings.Create, nil, TTestMessages.Create, nil);

    Styles := TStringList.Create;
    try
        TVCLStyleService.FillStyleList(Styles);
        S := FContext.SettingsManager.Data;
        if Styles.Count > 1 then
            S.UISettings.VCLStyle := Styles[1]
        else
            S.UISettings.VCLStyle := '';

        // Значения из реального settings.json пользователя: без них тест
        // не ловит расхождения комбо, зависящие от загруженных настроек
        S.CurrentLanguage := 'ru';
        S.SyncOnStart := False;
        S.SyncOnExit := False;
        S.AutoExportEnabled := True;
        S.AutoExportIntervalMinutes := 30;
        S.AutoExportDefined := True;
        S.TagsMatchAll := False;
        S.SecurityScanStrict := True;
        S.SecurityBackgroundScanEnabled := True;
        S.SecurityBackgroundScanIntervalMinutes := 30;
        S.SecurityBackgroundScanDefined := True;
        S.DbLauncherShowMode := LAUNCHER_SHOW_ALWAYS;
        S.DbLauncherDefined := True;
        S.Backup.Enabled := True;
        S.Backup.IntervalSeconds := 86400;
        S.Backup.Keep := 3;
        S.BackupDefined := True;
        S.UISettings.SnippetListColumns := 7;
        S.UISettings.SnippetListColumnsDefined := True;
        S.Local.TimeoutMs := DEFAULT_LOCAL_TIMEOUT_MS;
        S.Local.MaxOutputBytes := DEFAULT_LOCAL_MAX_OUTPUT_BYTES;
        S.Local.Mode := LOCAL_MODE_STDOUT;
        S.Local.Defined := True;
        S.Hotkeys.QuickSearch.Modifiers := 1;
        S.Hotkeys.QuickSearch.Key := Ord('Q');
        S.Hotkeys.QuickSearch.Enabled := True;
        S.Hotkeys.PasswordGen.Modifiers := 3;
        S.Hotkeys.PasswordGen.Key := Ord('G');
        S.Hotkeys.PasswordGen.Enabled := True;
        S.Hotkeys.RepeatLast.Modifiers := 1;
        S.Hotkeys.RepeatLast.Key := Ord('V');
        S.Hotkeys.RepeatLast.Enabled := True;
        S.Hotkeys.FavoriteSlots.Modifiers := 1;
        S.Hotkeys.FavoriteSlots.Key := Ord('1');
        S.Hotkeys.FavoriteSlots.Enabled := True;
        FContext.SettingsManager.Data := S;
        TVCLStyleService.ApplyStyle(S.UISettings.VCLStyle);
    finally
        Styles.Free;
    end;

    FForm := TSettingsForm.Create(nil);
    FForm.Initialize(FContext);
    FForm.WarmUpPaint;
    FForm.PrepareGuardedShow;
    FForm.Show;
    Application.ProcessMessages;
end;

procedure TSettingsFormDirtyTests.TearDown;
begin
    FreeAndNil(FNavTimer);
    FreeAndNil(FForm);
    FContext := nil;
    TVCLStyleService.ApplyStyle('');
    FreeAndNil(FConn);
end;

procedure TSettingsFormDirtyTests.NavigateAndClose(Sender: TObject);
var
    I: Integer;
    SettingsForm: TSettingsForm;
begin
    FNavTimer.Enabled := False;
    SettingsForm := nil;
    for I := 0 to Screen.FormCount - 1 do
        if Screen.Forms[I] is TSettingsForm then
        begin
            SettingsForm := TSettingsForm(Screen.Forms[I]);
            Break;
        end;

    if SettingsForm = nil then
        Exit;

    FSnapshotBefore := SettingsForm.BuildUISnapshot;
    for I := 0 to SettingsForm.lvNav.Items.Count - 1 do
    begin
        SettingsForm.lvNav.ItemIndex := I;
        SettingsForm.lvNavChange(SettingsForm.lvNav);
        Application.ProcessMessages;
    end;
    FSnapshotAfter := SettingsForm.BuildUISnapshot;
    FDirtyBeforeClose := SettingsForm.IsUIChanged;
    SettingsForm.ModalResult := mrCancel;
end;

procedure TSettingsFormDirtyTests.NavigateCategories_NoEdits_StaysClean;
var
    InitialSnapshot: string;
    CanClose: Boolean;
    I: Integer;
begin
    InitialSnapshot := FForm.BuildUISnapshot;
    Assert.IsFalse(FForm.IsUIChanged, 'открытие настроек без правок не должно помечать форму');
    CanClose := True;
    FForm.FormCloseQuery(FForm, CanClose);
    Assert.IsTrue(CanClose, 'закрытие без правок не должно показывать предупреждение');

    for I := 0 to FForm.lvNav.Items.Count - 1 do
    begin
        FForm.lvNav.ItemIndex := I;
        FForm.lvNavChange(FForm.lvNav);
        Assert.AreEqual(InitialSnapshot, FForm.BuildUISnapshot,
            'переход на раздел ' + IntToStr(I) + ' не должен менять снимок UI');
    end;

    Assert.IsFalse(FForm.IsUIChanged, 'переходы по разделам не должны вызывать предупреждение');
end;

procedure TSettingsFormDirtyTests.NavigateAfterEdit_StaysDirty;
begin
    FForm.cbTagsMatchAll.Checked := not FForm.cbTagsMatchAll.Checked;
    Assert.IsTrue(FForm.IsUIChanged, 'правка должна помечать форму');

    FForm.lvNav.ItemIndex := 1;
    FForm.lvNavChange(FForm.lvNav);

    Assert.IsTrue(FForm.IsUIChanged,
        'переход после правки не должен скрывать несохранённые изменения');
end;

procedure TSettingsFormDirtyTests.ExecuteModal_NavigateCategories_NoEdits_StaysClean;
begin
    FNavTimer := TTimer.Create(nil);
    FNavTimer.Interval := 200;
    FNavTimer.OnTimer := NavigateAndClose;
    FNavTimer.Enabled := True;

    TSettingsForm.ExecuteModal(nil, FContext);

    Assert.AreEqual(FSnapshotBefore, FSnapshotAfter,
        'реальный ShowModal: переходы по разделам не должны менять снимок UI');
    Assert.IsFalse(FDirtyBeforeClose,
        'реальный ShowModal: закрытие без правок не должно показывать предупреждение');
end;

{ TSettingsRecentDatabasesTests }

function TSettingsRecentDatabasesTests.SettingsPath: string;
begin
    Result := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), 'settings.json');
end;

function TSettingsRecentDatabasesTests.TempDbFile(const AName: string): string;
begin
    // Реальный файл на диске: RemoveMissingRecentDatabases удаляет
    // только записи с несуществующими файлами
    Result := TPath.Combine(TPath.GetDirectoryName(ParamStr(0)), AName);
    TFile.WriteAllText(Result, '', TEncoding.ASCII);
end;

procedure TSettingsRecentDatabasesTests.Setup;
begin
    SafeDeleteIfPresent(SettingsPath);
    SafeDeleteIfPresent(SettingsPath + '.tmp');
end;

procedure TSettingsRecentDatabasesTests.TearDown;
var
    I: Integer;
begin
    SafeDeleteIfPresent(SettingsPath);
    SafeDeleteIfPresent(SettingsPath + '.tmp');
    for I := 1 to RECENT_DATABASES_LIMIT + 1 do
        SafeDeleteIfPresent(TPath.Combine(TPath.GetDirectoryName(ParamStr(0)),
            'mru_test_' + IntToStr(I) + '.sqlite'));
end;

procedure TSettingsRecentDatabasesTests.AddRecentDatabase_InsertsFrontAndDedupes;
var
    S: TAppSettings;
begin
    S := Default(TAppSettings);
    AddRecentDatabase(S, 'C:\db\a.sqlite');
    AddRecentDatabase(S, 'C:\db\b.sqlite');
    // Повторное открытие поднимает базу наверх, а не дублирует
    AddRecentDatabase(S, 'c:\DB\A.sqlite');
    Assert.AreEqual(2, S.RecentDatabases.Count);
    Assert.AreEqual(NormalizeDbProfilePath('C:\db\a.sqlite'),
        S.RecentDatabases.Items[0]);
    Assert.AreEqual(NormalizeDbProfilePath('C:\db\b.sqlite'),
        S.RecentDatabases.Items[1]);
end;

procedure TSettingsRecentDatabasesTests.AddRecentDatabase_CapsAtLimit;
var
    S: TAppSettings;
    I: Integer;
begin
    S := Default(TAppSettings);
    for I := 1 to RECENT_DATABASES_LIMIT + 3 do
        AddRecentDatabase(S, 'C:\db\db' + IntToStr(I) + '.sqlite');
    Assert.AreEqual(RECENT_DATABASES_LIMIT, S.RecentDatabases.Count);
    // Самая свежая - первая, самые старые обрезаны
    Assert.AreEqual(NormalizeDbProfilePath('C:\db\db13.sqlite'),
        S.RecentDatabases.Items[0]);
    Assert.AreEqual(NormalizeDbProfilePath('C:\db\db4.sqlite'),
        S.RecentDatabases.Items[RECENT_DATABASES_LIMIT - 1]);
end;

procedure TSettingsRecentDatabasesTests.AddRecentDatabase_MemoryOrEmpty_Ignored;
var
    S: TAppSettings;
begin
    S := Default(TAppSettings);
    AddRecentDatabase(S, ':memory:');
    AddRecentDatabase(S, '');
    Assert.AreEqual(0, S.RecentDatabases.Count);
end;

procedure TSettingsRecentDatabasesTests.RemoveRecentDatabase_RemovesPathAndProfile;
var
    S: TAppSettings;
    P: TDbSecurityProfile;
begin
    S := Default(TAppSettings);
    AddRecentDatabase(S, 'C:\db\a.sqlite');
    P := GetDbProfile(S, 'C:\db\a.sqlite');
    P.KeyMode := DB_KEYMODE_DPAPI;
    P.Key := 'c2VjcmV0a2V5YmFzZTY0';
    SaveDbProfile(S, P);
    AddRecentDatabase(S, 'C:\db\b.sqlite');

    RemoveRecentDatabase(S, 'C:\db\a.sqlite');
    Assert.AreEqual(1, S.RecentDatabases.Count);
    Assert.AreEqual(NormalizeDbProfilePath('C:\db\b.sqlite'),
        S.RecentDatabases.Items[0]);
    Assert.AreEqual(-1, FindDbProfileIndex(S, 'C:\db\a.sqlite'));
end;

procedure TSettingsRecentDatabasesTests.RemoveMissingDatabasePaths_KeepsExistingFiles;
var
    S: TAppSettings;
    Existing, Ghost, Ghost2: string;
begin
    Existing := TempDbFile('mru_test_1.sqlite');
    Ghost := 'C:\db\missing1.sqlite';
    Ghost2 := 'C:\db\missing2.sqlite';
    S := Default(TAppSettings);
    AddRecentDatabase(S, Existing);
    AddRecentDatabase(S, Ghost);
    AddRecentDatabase(S, Ghost2);
    // Профиль призрачной базы тоже удаляется
    SaveDbProfile(S, GetDbProfile(S, Ghost));

    Assert.AreEqual(2, RemoveMissingDatabasePaths(S));
    Assert.AreEqual(1, S.RecentDatabases.Count);
    Assert.AreEqual(NormalizeDbProfilePath(Existing), S.RecentDatabases.Items[0]);
    Assert.AreEqual(-1, FindDbProfileIndex(S, Ghost));
end;

procedure TSettingsRecentDatabasesTests.RemoveMissingDatabasePaths_CleansProfileOnlyEntries;
var
    S: TAppSettings;
    Existing: string;
begin
    // База есть только в профилях (без записи в недавних) и файла нет -
    // cleanup снимает и такой профиль; существующая недавняя остаётся
    Existing := TempDbFile('mru_test_2.sqlite');
    S := Default(TAppSettings);
    SaveDbProfile(S, GetDbProfile(S, 'C:\db\missing.sqlite'));
    AddRecentDatabase(S, Existing);

    Assert.AreEqual(1, RemoveMissingDatabasePaths(S));
    Assert.AreEqual(1, S.RecentDatabases.Count);
    Assert.AreEqual(0, S.DbProfiles.Count);
end;

procedure TSettingsRecentDatabasesTests.GetAllDatabasePaths_MergesProfilesWithoutDuplicates;
var
    S: TAppSettings;
    Paths: TArray<string>;
begin
    S := Default(TAppSettings);
    AddRecentDatabase(S, 'C:\db\a.sqlite');
    SaveDbProfile(S, GetDbProfile(S, 'C:\db\b.sqlite'));
    // Профиль недавней базы не дублируется в объединённом списке
    SaveDbProfile(S, GetDbProfile(S, 'C:\db\a.sqlite'));

    Paths := GetAllDatabasePaths(S);
    Assert.AreEqual(2, Integer(Length(Paths)));
    Assert.AreEqual(NormalizeDbProfilePath('C:\db\a.sqlite'), Paths[0]);
    Assert.AreEqual(NormalizeDbProfilePath('C:\db\b.sqlite'), Paths[1]);
end;

procedure TSettingsRecentDatabasesTests.SaveLoad_Roundtrip_PreservesRecents;
var
    M: ISettingsManager;
    S: TAppSettings;
begin
    M := TSettingsManager.Create;
    S := M.Data;
    AddRecentDatabase(S, 'C:\db\a.sqlite');
    AddRecentDatabase(S, 'C:\db\b.sqlite');
    M.Data := S;
    M.Save;
    M := nil;

    M := TSettingsManager.Create;
    M.Load;
    S := M.Data;
    Assert.AreEqual(2, S.RecentDatabases.Count);
    Assert.AreEqual(NormalizeDbProfilePath('C:\db\b.sqlite'),
        S.RecentDatabases.Items[0]);
    M := nil;
end;

end.
