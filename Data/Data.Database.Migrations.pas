unit Data.Database.Migrations;

interface

uses
    Common.CmdLine,
    Core.Entities.Snippet,
    FireDAC.Comp.Client,
    MacroEngine,
    MacroInputTypes,
    System.SysUtils
    ;

const
    // Сколько последних auto_-автобэкапов хранится рядом с файлом БД
    // Дефолт ротации: сколько последних auto_-автобэкапов хранится рядом с БД
    AUTO_BACKUP_KEEP = 3;

    // Дефолтный минимальный интервал между автобэкапами, секунды (раз в сутки)
    AUTO_BACKUP_INTERVAL_SECONDS = 86400;

    // Текущая версия схемы БД. При изменении схемы:
    //   1) создать Database\Migrations\V<номер>__<имя>.sql (идемпотентные инструкции)
    //   2) зарегистрировать имя ресурса в Database\Migrations\Migrations.rc
    //   3) добавить шаг в реестр MIGRATIONS (implementation)
    //   4) увеличить APP_DB_VERSION
    //   5) синхронизировать "PRAGMA user_version" в Database\Schema\000_schema_init.sql
    // Экспортирована в interface, потому что Tests.DbMigrations обращается к ней
    // напрямую через uses. Из implementation тесты не увидят эту константу.
    APP_DB_VERSION = 18;

    // Сколько последних резервных копий хранится рядом с файлом БД
    // Экспортирована для тестов (Tests.DbMigrations)
    MIGRATION_BACKUP_KEEP = 3;

    // Сколько последних pre_import_-снапшотов хранится рядом с файлом БД
    // Экспортирована для тестов (Tests.DbMigrations)
    IMPORT_SNAPSHOT_KEEP = 3;

    // Диагностика: предупреждения не мешают работе, но требуют внимания
    DOCTOR_EXIT_WARN = 1;

type
    // БД создана более новой версией приложения - применять миграции (и откат) нельзя
    ESchemaVersionError = class(Exception);

    // Сбой применения миграции; текст содержит номер шага и путь к резервной копии
    ESchemaMigrationError = class(Exception);

    // Поставщик SQL-текста миграции: по умолчанию читает RCDATA-ресурс exe.
    // Вынесен в тип, чтобы тесты могли подгружать SQL напрямую с диска.
    TMigrationSQLLoader = reference to function(const AResourceName: string): string;

    TDatabaseMigrator = class
    private
        FConnection: TFDConnection;
        FDatabaseFile: string;
        FSQLLoader: TMigrationSQLLoader;
        FAppliedCount: Integer;
        FBackupPath: string;
        function ReadUserVersion: Integer;
        procedure PruneBackups;
        function TableExists(const ATableName: string): Boolean;
        function ColumnExists(const ATableName, AColumnName: string): Boolean;
        procedure EnsureSnippetColumn(const AColumnName, ADDL: string);
        procedure EnsureChainColumn(const AColumnName, ADDL: string);
        procedure EnsureChainStepColumn(const AColumnName, ADDL: string);
        procedure EnsureRunColumn(const AColumnName, ADDL: string);
        procedure EnsureRunIndexes;
        procedure ApplyColumnGuards(AVersion: Integer);
        procedure ApplyStep(AVersion: Integer; const AResourceName: string);
    public
        constructor Create(AConnection: TFDConnection; const ADatabaseFile: string;
            ASQLLoader: TMigrationSQLLoader = nil);
        // Накатывает недостающие миграции, по одной транзакции на шаг.
        // Перед первым шагом создаёт резервную копию файла БД.
        // Если схема актуальна - не делает ничего.
        procedure Run;
        function CurrentVersion: Integer;
        // Снапшот файла БД через VACUUM INTO (безопасен при активных писателях).
        // Без параметра - копия с меткой времени рядом с БД, участвует в ротации
        // MIGRATION_BACKUP_KEEP; с параметром - копия в указанный файл без ротации.
        procedure CreateBackup(const ATargetFile: string = '');
        property AppliedCount: Integer read FAppliedCount;
        property BackupPath: string read FBackupPath;
    end;

// Снапшот файла БД перед массовым импортом markdown: VACUUM INTO в
// <имя БД>.pre_import_<метка времени>.bak рядом с БД + ротация,
// хранящая IMPORT_SNAPSHOT_KEEP последних копий.
// Для :memory:/отсутствующего файла БД возвращает '' (снапшотить нечего).
function CreateImportSnapshot(AConnection: TFDConnection;
    const ADatabaseFile: string): string;

// Автобэкап при открытии БД: VACUUM INTO в <имя БД>.auto_<метка времени>.bak
// рядом с БД + ротация, хранящая AKeep последних копий.
// Страж интервала: если свежайшая копия с корректной меткой в имени моложе
// AIntervalSeconds секунд, возвращается '' (частые перезапуски приложения
// не затирают точки восстановления). AForce = принудительная копия
// («Создать копию сейчас»): интервал игнорируется, ротация применяется.
// Для :memory:/отсутствующего файла БД возвращает '' (бэкапить нечего).
function CreateAutoBackup(AConnection: TFDConnection;
    const ADatabaseFile: string;
    AIntervalSeconds: Integer = AUTO_BACKUP_INTERVAL_SECONDS;
    AKeep: Integer = AUTO_BACKUP_KEEP;
    AForce: Boolean = False): string;

// Автобэкап на отдельном короткоживущем соединении: основное соединение GUI
// не затрагивается, функция безопасна для вызова из фонового потока.
// Параметры соединения как у консольных команд (/backup): работа параллельно
// с запущенным приложением. ADbKey - материал ключа шифрования (base64);
// пустое значение = БД открывается как незашифрованная. Остальное - как
// CreateAutoBackup.
function CreateAutoBackupStandalone(const ADatabaseFile: string;
    AIntervalSeconds: Integer = AUTO_BACKUP_INTERVAL_SECONDS;
    AKeep: Integer = AUTO_BACKUP_KEEP;
    AForce: Boolean = False;
    const ADbKey: string = ''): string;

// Свежайшая авто-копия (auto_*.bak) рядом с файлом БД: путь и метка времени
// из имени файла ( Stamp = 0, если копий с корректной меткой нет).
// Для :memory:/отсутствующей папки возвращает ''.
function FindLatestAutoBackup(const ADatabaseFile: string;
    out AStamp: TDateTime): string;

// Истёк ли интервал автобэкапа: True, если копий с корректной меткой нет
// либо свежайшая старше AIntervalSeconds секунд. Без создания копии -
// для периодических проверок во время долгой работы приложения
function AutoBackupDue(const ADatabaseFile: string;
    AIntervalSeconds: Integer): Boolean;

// Результат одной проверки `doctor`. Fix - рекомендация, не команда:
// doctor ничего не меняет в установке и БД.
type
TDoctorStatus = (dsOk, dsInfo, dsWarn, dsFail);

TDoctorCheck = record
    Name: string;
    Status: TDoctorStatus;
    Detail: string;
    Fix: string;
end;

function BuildDoctorChecks(const Params: TCmdLineParams): TArray<TDoctorCheck>;
function DoctorExitCode(const Checks: TArray<TDoctorCheck>): Integer;
function DoctorChecksToJson(const Checks: TArray<TDoctorCheck>): string;
function ExecuteDoctorCommand(const Params: TCmdLineParams): Integer;

// Неинтерактивные команды над библиотекой сниппетов. Вывод - компактный JSON
// в stdout (-list, -search) или JSON-бандл в файл (-export). GUI и IAppContext
// не используются, поэтому команды работают при уже запущенном приложении.
function ExecuteListCommand(const Params: TCmdLineParams): Integer;
function ExecuteSearchCommand(const Params: TCmdLineParams): Integer;
function ExecuteExportCommand(const Params: TCmdLineParams): Integer;
// -run=<id> -dry-run: только предпросмотр, без печати и без записи статистики
function ExecuteRunCommand(const Params: TCmdLineParams): Integer;

// -check-deny=<file> -title=<текст>: проверка заголовка окна по политике.
// БД не требуется; exit 0 - политика оценена, 3 - невалидный файл, 4 - нет файла
function ExecuteCheckDenyCommand(const Params: TCmdLineParams): Integer;

// Чистая сборка JSON-массива сниппетов: вынесена из команд, чтобы тестировать
// форму вывода без перехвата консоли
function SnippetsToJson(const Snippets: TArray<TSnippetDTO>;
    AIncludeContent: Boolean): string;

// Чистая сборка JSON-транскрипта: тестируется без перехвата консоли и БД.
// Пароли в полях macro/detail заменяются на [redacted].
function RunDryRunToJson(const Snippet: TSnippetDTO;
    const Transcript: TArray<TTranscriptLine>;
    const UnknownCommands: TArray<string>): string;

// Консольный режим ключа /migrate: накатывает схему и завершает процесс
// с кодом возврата (без GUI и мьютекса единственного экземпляра).
// Путь к БД берётся из Params.DbPath (ключ /db).
function ExecuteMigrateCommand(const Params: TCmdLineParams): Integer;

// Единая точка входа консольных команд: /help, /version, /newdb, /migrate,
// /backup, /checkdb. Возвращает код возврата процесса. Вызывается до мьютекса
// единственного экземпляра, поэтому работает и при уже запущенном GUI.
function ExecuteMaintenanceCommand(const Params: TCmdLineParams): Integer;

// Чтение RCDATA-ресурса как UTF8-текста (общее для TAppDatabase и раннера)
function LoadSQLResource(const ResourceName: string): string;

implementation

uses
    Common.AppVersion,
    Common.Helpers,
    Common.JsonSerializer,
    Common.Localization,
    Common.QueryLanguage,
    Common.Settings,
    Core.Entities.Tag,
    Core.Entities.User,
    Core.Interfaces.Data,
    Core.Interfaces.Settings,
    Data.Database.Security,
    DenyPolicyService,
    FireDAC.Comp.DataSet,
    FireDAC.Comp.Script,
    FireDAC.Phys.SQLite,
    SnippetRepository,
    Core.Entities.RunAudit,
    RunAuditRepository,
    System.Classes,
    System.DateUtils,
    System.Generics.Collections,
    System.Generics.Defaults,
    System.IOUtils,
    System.JSON,
    UserRepository,
    Winapi.Windows
    ;

type
    TMigrationStep = record
        Version: Integer;
        ResourceName: string;
    end;

const
    // APP_DB_VERSION, MIGRATION_BACKUP_KEEP, IMPORT_SNAPSHOT_KEEP
    // перенесены в interface — используются Tests.DbMigrations напрямую через uses.
    // Реестр миграций и коды возврата остаются здесь, они нужны только внутри юнита.

    // Коды возврата консольных команд (/migrate, /backup, /checkdb, /newdb)
    MIGRATE_EXIT_OK           = 0;
    MIGRATE_EXIT_NEWER_SCHEMA = 2;
    MIGRATE_EXIT_FAILED       = 3;
    MIGRATE_EXIT_NO_FILE      = 4;
    MIGRATE_EXIT_INTEGRITY    = 5;

    // Реестр применяемых миграций, по возрастанию версии.
    // v2..v6 в истории не выделялись отдельными шагами - их изменения
    // включены в базовый скрипт V001 (все шаги идемпотентны).
    MIGRATIONS: array [0..12] of TMigrationStep = (
        (Version: 1;  ResourceName: 'SCHEMA_MIGRATION_001'),
        (Version: 7;  ResourceName: 'SCHEMA_MIGRATION_007'),
        (Version: 8;  ResourceName: 'SCHEMA_MIGRATION_008'),
        (Version: 9;  ResourceName: 'SCHEMA_MIGRATION_009'),
        (Version: 10; ResourceName: 'SCHEMA_MIGRATION_010'),
        (Version: 11; ResourceName: 'SCHEMA_MIGRATION_011'),
        (Version: 12; ResourceName: 'SCHEMA_MIGRATION_012'),
        (Version: 13; ResourceName: 'SCHEMA_MIGRATION_013'),
        (Version: 14; ResourceName: 'SCHEMA_MIGRATION_014'),
        (Version: 15; ResourceName: 'SCHEMA_MIGRATION_015'),
        (Version: 16; ResourceName: 'SCHEMA_MIGRATION_016'),
        (Version: 17; ResourceName: 'SCHEMA_MIGRATION_017'),
        (Version: 18; ResourceName: 'SCHEMA_MIGRATION_018')
    );

function LoadSQLResource(const ResourceName: string): string;
var
    ResStream: TResourceStream;
    SL: TStringList;
begin
    ResStream := TResourceStream.Create(HInstance, ResourceName, RT_RCDATA);
    try
        SL := TStringList.Create;
        try
            SL.LoadFromStream(ResStream, TEncoding.UTF8);
            Result := SL.Text;
        finally
            SL.Free;
        end;
    finally
        ResStream.Free;
    end;
end;

constructor TDatabaseMigrator.Create(AConnection: TFDConnection;
    const ADatabaseFile: string; ASQLLoader: TMigrationSQLLoader);
begin
    inherited Create;
    FConnection := AConnection;
    FDatabaseFile := ADatabaseFile;

    if Assigned(ASQLLoader) then
        FSQLLoader := ASQLLoader
    else
        FSQLLoader := LoadSQLResource;
end;

function TDatabaseMigrator.ReadUserVersion: Integer;
begin
    Result := FConnection.ExecSQLScalar('PRAGMA user_version');
end;

function TDatabaseMigrator.CurrentVersion: Integer;
begin
    Result := ReadUserVersion;
end;

procedure TDatabaseMigrator.Run;
var
    Current, I: Integer;
begin
    Current := ReadUserVersion;

    if Current > APP_DB_VERSION then
        raise ESchemaVersionError.Create(
            TUIStateLoader.GetMessage('DB.NewerVersion',
                [IntToStr(Current), IntToStr(APP_DB_VERSION)]));

    FAppliedCount := 0;
    if Current = APP_DB_VERSION then
        Exit;

    CreateBackup;

    for I := Low(MIGRATIONS) to High(MIGRATIONS) do
        if MIGRATIONS[I].Version > Current then
        begin
            ApplyStep(MIGRATIONS[I].Version, MIGRATIONS[I].ResourceName);
            Inc(FAppliedCount);
        end;
end;

procedure TDatabaseMigrator.ApplyStep(AVersion: Integer; const AResourceName: string);
var
    ErrMsg: string;
    Script: TFDScript;
begin
    Script := TFDScript.Create(nil);
    try
        Script.Connection := FConnection;
        Script.SQLScripts.Add.SQL.Text := FSQLLoader(AResourceName);

        // Одна транзакция на миграцию: шаг применяется целиком или полностью откатывается.
        // PRAGMA user_version транзакционна в SQLite, поэтому версия растёт вместе со схемой.
        FConnection.StartTransaction;
        try
            Script.ExecuteAll;
            ApplyColumnGuards(AVersion);
            FConnection.ExecSQL(Format('PRAGMA user_version = %d;', [AVersion]));
            FConnection.Commit;
        except
            on E: Exception do
            begin
                FConnection.Rollback;

                ErrMsg := TUIStateLoader.GetMessage('DB.MigrateFailed',
                    [IntToStr(AVersion), E.Message]);

                if FBackupPath <> '' then
                    ErrMsg := ErrMsg + sLineBreak +
                        TUIStateLoader.GetMessage('DB.BackupCreated', [FBackupPath]);

                raise ESchemaMigrationError.Create(ErrMsg);
            end;
        end;
    finally
        Script.Free;
    end;
end;

procedure TDatabaseMigrator.ApplyColumnGuards(AVersion: Integer);
begin
    // ALTER TABLE ADD COLUMN не поддерживает IF NOT EXISTS, поэтому
    // добавление колонок проверяется по pragma_table_info в коде раннера
    case AVersion of
        7:  EnsureSnippetColumn('is_security_ignored', 'INTEGER NOT NULL DEFAULT 0');
        11: EnsureSnippetColumn('language', 'TEXT NOT NULL DEFAULT ''bash''');
        12: EnsureSnippetColumn('language_locked', 'INTEGER NOT NULL DEFAULT 0');
        14: EnsureChainColumn('auto_enter', 'INTEGER NOT NULL DEFAULT 0');
        17:
        begin
            EnsureChainStepColumn('timeout_ms', 'INTEGER NOT NULL DEFAULT 0');
            EnsureChainStepColumn('target_window', 'TEXT NOT NULL DEFAULT ' + QuotedStr(''));
            EnsureChainStepColumn('continue_on_error', 'INTEGER NOT NULL DEFAULT 0');
            EnsureChainStepColumn('vars', 'TEXT NOT NULL DEFAULT ' + QuotedStr(''));
        end;
        16:
        begin
            EnsureRunColumn('command_snapshot', 'TEXT NOT NULL DEFAULT ' + QuotedStr(''));
            EnsureRunColumn('host_id', 'INTEGER REFERENCES hosts(id) ON DELETE SET NULL');
            EnsureRunColumn('target_window_class', 'TEXT NOT NULL DEFAULT ' + QuotedStr(''));
            EnsureRunColumn('target_window_title', 'TEXT NOT NULL DEFAULT ' + QuotedStr(''));
            EnsureRunColumn('mode', 'TEXT NOT NULL DEFAULT ''real''');
            EnsureRunColumn('status', 'TEXT NOT NULL DEFAULT ''typed''');
            EnsureRunColumn('started_at', 'INTEGER NOT NULL DEFAULT 0');
            EnsureRunColumn('duration_ms', 'INTEGER');
            EnsureRunColumn('local_exit_code', 'INTEGER');
            EnsureRunColumn('error', 'TEXT NOT NULL DEFAULT ' + QuotedStr(''));
            EnsureRunColumn('chain_id', 'INTEGER NOT NULL DEFAULT 0');
            EnsureRunColumn('chain_step', 'INTEGER NOT NULL DEFAULT 0');
            EnsureRunIndexes;
        end;
    end;
end;

procedure TDatabaseMigrator.EnsureSnippetColumn(const AColumnName, ADDL: string);
begin
    if (not TableExists('snippets')) or ColumnExists('snippets', AColumnName) then
        Exit;

    // SAST-триаж: AColumnName и ADDL - строковые литералы из ApplyColumnGuards
    // (case 7/11/12/14), не пользовательский ввод; SQL-инъекция исключена.
    // Имя колонки нельзя передать параметром - SQLite не поддерживает
    // плейсхолдеры в DDL идентификаторах.
    FConnection.ExecSQL(Format('ALTER TABLE snippets ADD COLUMN %s %s', [AColumnName, ADDL]));
end;

procedure TDatabaseMigrator.EnsureChainColumn(const AColumnName, ADDL: string);
begin
    if (not TableExists('snippet_chains')) or ColumnExists('snippet_chains', AColumnName) then
        Exit;

    // SAST-триаж: аналогично EnsureSnippetColumn - литеральные аргументы
    // из ApplyColumnGuards (case 14), идентификатор DDL параметром не передаётся.
    FConnection.ExecSQL(Format('ALTER TABLE snippet_chains ADD COLUMN %s %s', [AColumnName, ADDL]));
end;

procedure TDatabaseMigrator.EnsureChainStepColumn(const AColumnName, ADDL: string);
begin
    if (not TableExists('snippet_chain_steps')) or ColumnExists('snippet_chain_steps', AColumnName) then
        Exit;

    // SAST-триаж: аналогично EnsureSnippetColumn - литеральные аргументы
    // из ApplyColumnGuards (case 17), идентификатор DDL параметром не передаётся.
    FConnection.ExecSQL(Format('ALTER TABLE snippet_chain_steps ADD COLUMN %s %s', [AColumnName, ADDL]));
end;

procedure TDatabaseMigrator.EnsureRunColumn(const AColumnName, ADDL: string);
begin
    if (not TableExists('snippet_runs')) or ColumnExists('snippet_runs', AColumnName) then
        Exit;

    // SAST-триаж: аналогично EnsureSnippetColumn - литеральные аргументы
    // из ApplyColumnGuards (case 16), идентификатор DDL параметром не передаётся.
    FConnection.ExecSQL(Format('ALTER TABLE snippet_runs ADD COLUMN %s %s', [AColumnName, ADDL]));
end;

procedure TDatabaseMigrator.EnsureRunIndexes;
begin
    if not TableExists('snippet_runs') then
        Exit;

    // Индексы создаются после колонок: в старых БД их ещё нет,
    // поэтому в V016 SQL их быть не может.
    FConnection.ExecSQL(
        'CREATE INDEX IF NOT EXISTS ix_runs_status_time ON snippet_runs(status, run_at DESC)');
    FConnection.ExecSQL(
        'CREATE INDEX IF NOT EXISTS ix_runs_host_time ON snippet_runs(host_id, run_at DESC)');
end;

function TDatabaseMigrator.TableExists(const ATableName: string): Boolean;
begin
    Result := FConnection.ExecSQLScalar(
        'SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = ?',
        [ATableName]) > 0;
end;

function TDatabaseMigrator.ColumnExists(const ATableName, AColumnName: string): Boolean;
begin
    Result := FConnection.ExecSQLScalar(
        'SELECT COUNT(*) FROM pragma_table_info(?) WHERE name = ?',
        [ATableName, AColumnName]) > 0;
end;

// Имя резервной копии по умолчанию: файл БД + метка времени.
// Миллисекунды в метке исключают коллизию имени
// при повторных бэкапах в пределах одной секунды
function DefaultBackupFileName(const ADatabaseFile: string): string;
begin
    Result := ADatabaseFile + '.backup-' + FormatDateTime('yyyymmdd_hhnnsszzz', Now) + '.bak';
end;

procedure TDatabaseMigrator.CreateBackup(const ATargetFile: string);
var
    BackupFile: string;
    UseRotation: Boolean;
begin
    FBackupPath := '';

    // :memory: и несуществующие файлы бэкапировать нечего
    if (FDatabaseFile = '') or SameText(FDatabaseFile, ':memory:') or
        (not TFile.Exists(FDatabaseFile)) then
        Exit;

    UseRotation := ATargetFile = '';
    if UseRotation then
        BackupFile := DefaultBackupFileName(FDatabaseFile)
    else
        BackupFile := ATargetFile;

    try
        try
            // VACUUM INTO создаёт целостный снапшот с учётом WAL и работает
            // параллельно с писателями (WAL-читатели не блокируются).
            // Существующий файл не перезаписывает - удаляем на всякий случай
            // (совпадение метки времени до секунды маловероятно).
            if TFile.Exists(BackupFile) then
                TFile.Delete(BackupFile);

            // SAST-триаж: путь BackupFile формируется из FDatabaseFile/ATargetFile,
            // QuotedStr экранирует одинарные кавычки; VACUUM INTO принимает
            // только строковый литерал, параметр тут не поддерживается.
            FConnection.ExecSQL('VACUUM INTO ' + QuotedStr(BackupFile));
        except
            // Запасной путь для старых SQLite без VACUUM INTO:
            // сброс WAL в основной файл и прямое копирование
            FConnection.ExecSQL('PRAGMA wal_checkpoint(TRUNCATE)');
            TFile.Copy(FDatabaseFile, BackupFile, True);
        end;
    except
        on E: Exception do
            // Без резервной копии схему менять нельзя - прерываем до первого шага
            raise ESchemaMigrationError.Create(
                TUIStateLoader.GetMessage('DB.BackupFailed', [FDatabaseFile, E.Message]));
    end;

    FBackupPath := BackupFile;

    // Ротация по умолчанию применяется только к копиям с автогенерируемым
    // именем; явно заданный файл пользователь ротирует сам
    if UseRotation then
        PruneBackups;
end;

procedure TDatabaseMigrator.PruneBackups;
var
    Files: TArray<string>;
    I: Integer;
begin
    if FBackupPath = '' then
        Exit;

    Files := TDirectory.GetFiles(TPath.GetDirectoryName(FDatabaseFile),
        TPath.GetFileName(FDatabaseFile) + '.backup-*.bak');

    if Length(Files) <= MIGRATION_BACKUP_KEEP then
        Exit;

    // Имя содержит метку времени yyyymmdd_hhnnss, поэтому лексикографическая
    // сортировка по убыванию ставит первыми самые свежие копии
    TArray.Sort<string>(Files,
        TComparer<string>.Construct(
            function(const ALeft, ARight: string): Integer
            begin
                Result := CompareText(ARight, ALeft);
            end));

    for I := MIGRATION_BACKUP_KEEP to High(Files) do
        TFile.Delete(Files[I]);
end;

// Метка времени из имени авто-копии (<имя БД>.auto_yyyymmdd_hhnnsszzz.bak).
// Имя не разбирается - 0 (файл не участвует в страже интервала)
function ParseAutoBackupStamp(const ABackupFile: string): TDateTime;
var
    Token: string;
    P: Integer;
    Y, M, D, Hh, Mm, Ss: Integer;
begin
    Result := 0;

    P := Pos('.auto_', ABackupFile);
    if P = 0 then
        Exit;

    // Ровно 15 значащих символов yyyymmdd_hhnnss; миллисекунды в хвосте
    // для стража интервала не нужны
    Token := Copy(ABackupFile, P + Length('.auto_'), 15);
    if (Length(Token) <> 15) or (Token[9] <> '_') then
        Exit;

    if (not TryStrToInt(Copy(Token, 1, 4), Y)) or
        (not TryStrToInt(Copy(Token, 5, 2), M)) or
        (not TryStrToInt(Copy(Token, 7, 2), D)) or
        (not TryStrToInt(Copy(Token, 10, 2), Hh)) or
        (not TryStrToInt(Copy(Token, 12, 2), Mm)) or
        (not TryStrToInt(Copy(Token, 14, 2), Ss)) then
        Exit;

    // Некорректные даты/времени Encode* переводят в исключение
    try
        Result := EncodeDate(Y, M, D) + EncodeTime(Hh, Mm, Ss, 0);
    except
        Result := 0;
    end;
end;

// Свежайшая авто-копия рядом с БД: путь и метка времени из имени файла.
// Копий с корректной меткой нет - пустой путь и AStamp = 0
function FindLatestAutoBackup(const ADatabaseFile: string;
    out AStamp: TDateTime): string;
var
    Files: TArray<string>;
    I: Integer;
    Stamp: TDateTime;
begin
    AStamp := 0;
    Result := '';

    if (ADatabaseFile = '') or SameText(ADatabaseFile, ':memory:') then
        Exit;

    if not TDirectory.Exists(TPath.GetDirectoryName(ADatabaseFile)) then
        Exit;

    Files := TDirectory.GetFiles(TPath.GetDirectoryName(ADatabaseFile),
        TPath.GetFileName(ADatabaseFile) + '.auto_*.bak');

    for I := 0 to High(Files) do
    begin
        Stamp := ParseAutoBackupStamp(Files[I]);
        if (Stamp <> 0) and (Stamp > AStamp) then
        begin
            AStamp := Stamp;
            Result := Files[I];
        end;
    end;
end;

function AutoBackupDue(const ADatabaseFile: string;
    AIntervalSeconds: Integer): Boolean;
var
    Latest: string;
    LatestStamp: TDateTime;
begin
    Latest := FindLatestAutoBackup(ADatabaseFile, LatestStamp);
    Result := (Latest = '') or
        (Now - LatestStamp >= AIntervalSeconds / SecsPerDay);
end;

// Ротация копий по маске: хранит AKeep последних по метке времени в имени.
// AKeep < 1 - лимита нет, ротация не выполняется
procedure PruneBackupFiles(const ADatabaseFile, AFileMask: string; AKeep: Integer);
var
    Files: TArray<string>;
    I: Integer;
begin
    if AKeep < 1 then
        Exit;

    Files := TDirectory.GetFiles(TPath.GetDirectoryName(ADatabaseFile), AFileMask);

    if Length(Files) <= AKeep then
        Exit;

    // Метка времени в имени гарантирует, что лексикографический порядок
    // совпадает с хронологией
    TArray.Sort<string>(Files,
        TComparer<string>.Construct(
            function(const ALeft, ARight: string): Integer
            begin
                Result := CompareText(ARight, ALeft);
            end));

    for I := AKeep to High(Files) do
        TFile.Delete(Files[I]);
end;

// Снапшот файла БД перед массовым импортом markdown: VACUUM INTO в
// <имя БД>.pre_import_<метка времени>.bak рядом с БД + ротация,
// хранящая IMPORT_SNAPSHOT_KEEP последних копий.
// Для :memory:/отсутствующего файла БД возвращает '' (снапшотить нечего).
function CreateImportSnapshot(AConnection: TFDConnection;
    const ADatabaseFile: string): string;
var
    BackupFile: string;
    Migrator: TDatabaseMigrator;
begin
    Result := '';
    BackupFile := ADatabaseFile + '.pre_import_' +
        FormatDateTime('yyyymmdd_hhnnsszzz', Now) + '.bak';

    // Снапшот выполняется ДО открытия транзакции импорта: VACUUM INTO
    // нельзя выполнять в активной транзакции на том же соединении
    Migrator := TDatabaseMigrator.Create(AConnection, ADatabaseFile);
    try
        Migrator.CreateBackup(BackupFile);
        Result := Migrator.BackupPath;
    finally
        Migrator.Free;
    end;

    if Result = '' then
        Exit;

    // Ротация: храним только IMPORT_SNAPSHOT_KEEP последних снапшотов
    PruneBackupFiles(ADatabaseFile,
        TPath.GetFileName(ADatabaseFile) + '.pre_import_*.bak',
        IMPORT_SNAPSHOT_KEEP);
end;

function CreateAutoBackup(AConnection: TFDConnection;
    const ADatabaseFile: string; AIntervalSeconds: Integer; AKeep: Integer;
    AForce: Boolean): string;
var
    BackupFile: string;
    Migrator: TDatabaseMigrator;
begin
    Result := '';

    // :memory: и несуществующие файлы бэкапировать нечего
    // (и сканировать папку нельзя - путь некорректен)
    if (ADatabaseFile = '') or SameText(ADatabaseFile, ':memory:') or
        (not TFile.Exists(ADatabaseFile)) then
        Exit;

    // Страж интервала: свежайшая копия моложе AIntervalSeconds секунд -
    // новая не создаётся. AForce («Создать копию сейчас») интервал
    // игнорирует: ручная копия нужна немедленно, независимо от графика
    if (not AForce) and (not AutoBackupDue(ADatabaseFile, AIntervalSeconds)) then
        Exit;

    BackupFile := ADatabaseFile + '.auto_' +
        FormatDateTime('yyyymmdd_hhnnsszzz', Now) + '.bak';
    // Now имеет миллисекундную точность: две копии подряд могут попасть
    // в одну миллисекунду, а VACUUM INTO в существующий файл не работает
    while TFile.Exists(BackupFile) do
    begin
        Sleep(2);
        BackupFile := ADatabaseFile + '.auto_' +
            FormatDateTime('yyyymmdd_hhnnsszzz', Now) + '.bak';
    end;

    // Снапшот выполняется вне транзакций: VACUUM INTO нельзя выполнять
    // в активной транзакции на том же соединении
    Migrator := TDatabaseMigrator.Create(AConnection, ADatabaseFile);
    try
        Migrator.CreateBackup(BackupFile);
        Result := Migrator.BackupPath;
    finally
        Migrator.Free;
    end;

    if Result = '' then
        Exit;

    // Ротация: храним только AKeep последних автобэкапов
    PruneBackupFiles(ADatabaseFile,
        TPath.GetFileName(ADatabaseFile) + '.auto_*.bak', AKeep);
end;

function CreateAutoBackupStandalone(const ADatabaseFile: string;
    AIntervalSeconds: Integer; AKeep: Integer; AForce: Boolean;
    const ADbKey: string): string;
var
    Connection: TFDConnection;
    DriverLink: TFDPhysSQLiteDriverLink;
begin
    Result := '';

    if (ADatabaseFile = '') or SameText(ADatabaseFile, ':memory:') or
        (not TFile.Exists(ADatabaseFile)) then
        Exit;

    // Отдельное короткоживущее соединение: VACUUM INTO читает БД и пишет
    // в новый файл, соединение GUI не затрагивается. Параметры как у
    // консольных команд (/backup) - работа параллельно с запущенным
    // приложением. ReadOnly не задаём: открытие WAL-БД может потребовать
    // восстановления wal-index (запись в -shm)
    DriverLink := nil;
    Connection := nil;
    try
        DriverLink := TFDPhysSQLiteDriverLink.Create(nil);
        ApplyEngineLinkage(DriverLink);
        Connection := TFDConnection.Create(nil);
        Connection.Params.Add('DriverID=SQLite');
        Connection.Params.Add('Database=' + ADatabaseFile);
        // SharedCache=False: блокировки как между процессами, а не табличные
        // внутри общего с GUI кэша
        Connection.Params.Add('SharedCache=False');
        // Без этих параметров FireDAC при открытии выполняет
        // "PRAGMA journal_mode = DELETE" и включает Exclusive-блокировки:
        // БД молча выводится из WAL, при активном писателе открытие падает
        Connection.Params.Add('JournalMode=WAL');
        Connection.Params.Add('LockingMode=Normal');
        Connection.Params.Add('BusyTimeout=5000');
        Connection.Params.Add('CharacterSet=utf8');
        if ADbKey <> '' then
            ApplyEncryptionParams(Connection.Params, ADbKey);
        // FireDAC перед каждым оператором сбрасывает busy_timeout в ноль,
        // если у оператора LockWait=False (дефолт)
        Connection.UpdateOptions.LockWait := True;
        Connection.Connected := True;

        Result := CreateAutoBackup(Connection, ADatabaseFile,
            AIntervalSeconds, AKeep, AForce);
    finally
        Connection.Free;
        DriverLink.Free;
    end;
end;

function ConsoleWriteTextW(hConsoleOutput: THandle; lpBuffer: PWideChar;
    nNumberOfCharsToWrite: DWORD; var lpNumberOfCharsWritten: DWORD;
    lpReserved: Pointer): BOOL; stdcall; external kernel32 name 'WriteConsoleW';

procedure ConsoleWrite(const AText: string);
var
    Handle: THandle;
    Src: TBytes;
    Written: DWORD;
    Line: string;
begin
    Handle := GetStdHandle(STD_OUTPUT_HANDLE);
    if (Handle = 0) or (Handle = INVALID_HANDLE_VALUE) then
        Exit;

    // Перевод строки добавляем сами: WriteConsoleW не делает этого,
    // а JSON и списки команд должны быть построчно читаемыми и в консоли
    Line := AText + sLineBreak;
    // В консоли пишем через WriteConsoleW (сохраняет Unicode),
    // при перенаправленном выводе (pipe/файл) - UTF8 через WriteFile
    if not ConsoleWriteTextW(Handle, PChar(Line), Length(Line), Written, nil) then
    begin
        Src := TEncoding.UTF8.GetBytes(Line);
        WriteFile(Handle, Src[0], Length(Src), Written, nil);
    end;
end;

// Материал ключа шифрования из settings.json для консольных команд.
// Сначала берётся per-DB профиль конкретного файла, при пустом -
// глобальный слот настроек (ключи, сохранённые до появления профилей).
// Консоль работает в том же каталоге, что и GUI, и под тем же
// пользователем, поэтому DPAPI-блоб разбирается штатно. Для режима
// passphrase без "запомнить" ключа нет нигде - вернётся ''
// и команда упадёт с ошибкой NOTADB (диалог ввода фразы - этап UI)
function ConsoleDbKeyMaterial(const ADbFile: string): string;
var
    M: ISettingsManager;
begin
    M := TSettingsManager.Create;
    try
        M.Load;
        Result := DbKeyMaterial(GetDbProfile(M.Data, ADbFile));
        if Result = '' then
            Result := DbKeyMaterial(M.Data.Db);
    finally
        M := nil;
    end;
end;

// Открывает существующий файл БД с рабочими PRAGMA и выполняет действие.
// Исключения маппятся в коды возврата консольных команд.
function ExecuteWithConnection(const ADbFile: string;
    const AAction: TFunc<TFDConnection, Integer>;
    const ADbKey: string = ''): Integer;
var
    Connection: TFDConnection;
    DriverLink: TFDPhysSQLiteDriverLink;
begin
    DriverLink := nil;
    Connection := nil;
    try
        DriverLink := TFDPhysSQLiteDriverLink.Create(nil);
        ApplyEngineLinkage(DriverLink);
        Connection := TFDConnection.Create(nil);
        try
            Connection.Params.Add('DriverID=SQLite');
            Connection.Params.Add('Database=' + ADbFile);
            // FireDAC глобально включает shared cache SQLite (табличные блокировки
            // между соединениями одного процесса); консольная команда должна
            // работать с блокировками как между процессами, как при запущенном GUI
            Connection.Params.Add('SharedCache=False');
            // Без этого параметра FireDAC при каждом открытии выполняет
            // "PRAGMA journal_mode = DELETE": БД молча выводится из WAL,
            // а при активном писателе открытие падает с ошибкой блокировки
            Connection.Params.Add('JournalMode=WAL');
            // Аналогично: дефолт FireDAC - "PRAGMA locking_mode = Exclusive",
            // что в WAL требует монопольного доступа ко всей БД
            Connection.Params.Add('LockingMode=Normal');
            // Задаётся параметром, а не PRAGMA после открытия: FireDAC
            // выполняет свои PRAGMA уже на этапе открытия
            Connection.Params.Add('BusyTimeout=5000');
            Connection.Params.Add('CharacterSet=utf8');
            if ADbKey <> '' then
                ApplyEncryptionParams(Connection.Params, ADbKey);
            // FireDAC перед каждым оператором сбрасывает busy_timeout в ноль,
            // если у оператора LockWait=False (дефолт)
            Connection.UpdateOptions.LockWait := True;
            Connection.Connected := True;
            Connection.ExecSQL('PRAGMA foreign_keys = ON');

            Result := AAction(Connection);
        except
            on E: ESchemaVersionError do
            begin
                Result := MIGRATE_EXIT_NEWER_SCHEMA;
                ConsoleWrite(E.Message);
            end;
            on E: ESchemaMigrationError do
            begin
                Result := MIGRATE_EXIT_FAILED;
                ConsoleWrite(E.Message);
            end;
            on E: Exception do
            begin
                Result := MIGRATE_EXIT_FAILED;
                ConsoleWrite(TUIStateLoader.GetMessage('DB.OpenError', [E.Message]));
            end;
        end;
    finally
        Connection.Free;
        DriverLink.Free;
    end;
end;

// Проверки пути к существующей БД, общие для /migrate, /backup и /checkdb.
// Возвращает True, если путь корректен; иначе печатает причину и код возврата.
function ResolveExistingDbFile(const ADbPath: string; out ADbFile: string): Integer;
begin
    Result := MIGRATE_EXIT_OK;

    if ADbPath = '' then
    begin
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.NoDbParam'));
        Exit(MIGRATE_EXIT_NO_FILE);
    end;

    ADbFile := ExpandFileName(ADbPath);

    // FireDAC при Connected := True молча создаёт несуществующий SQLite-файл,
    // поэтому путь проверяем явно: команды работают только с готовыми БД
    if not TFile.Exists(ADbFile) then
    begin
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.DbFileNotFound', [ADbFile]));
        Exit(MIGRATE_EXIT_NO_FILE);
    end;
end;

function ExecuteMigrateCommand(const Params: TCmdLineParams): Integer;
var
    DbFile: string;
begin
    Result := ResolveExistingDbFile(Params.DbPath, DbFile);
    if Result <> MIGRATE_EXIT_OK then
        Exit;

    Result := ExecuteWithConnection(DbFile,
        function(AConnection: TFDConnection): Integer
        var
            Migrator: TDatabaseMigrator;
        begin
            Migrator := TDatabaseMigrator.Create(AConnection, DbFile);
            try
                Migrator.Run;

                if Migrator.AppliedCount > 0 then
                    ConsoleWrite(TUIStateLoader.GetMessage('DB.MigratedSuccess',
                        [IntToStr(APP_DB_VERSION)]))
                else
                    ConsoleWrite(TUIStateLoader.GetMessage('DB.MigrateUpToDate',
                        [IntToStr(Migrator.CurrentVersion)]));

                if Migrator.BackupPath <> '' then
                    ConsoleWrite(TUIStateLoader.GetMessage('DB.BackupCreated',
                        [Migrator.BackupPath]));
            finally
                Migrator.Free;
            end;

            Result := MIGRATE_EXIT_OK;
        end, ConsoleDbKeyMaterial(DbFile));
end;

function ExecuteBackupCommand(const Params: TCmdLineParams): Integer;
var
    DbFile, TargetFile: string;
begin
    Result := ResolveExistingDbFile(Params.DbPath, DbFile);
    if Result <> MIGRATE_EXIT_OK then
        Exit;

    TargetFile := Params.BackupPath;
    if TargetFile <> '' then
    begin
        TargetFile := ExpandFileName(TargetFile);

        // Папка (существующая или с разделителем на конце) - копия
        // с автогенерируемым именем кладётся внутрь неё
        if TDirectory.Exists(TargetFile) or
            ((TargetFile <> '') and CharInSet(TargetFile[Length(TargetFile)], ['\', '/'])) then
            TargetFile := IncludeTrailingPathDelimiter(TargetFile) + DefaultBackupFileName(TPath.GetFileName(DbFile))
        else if TFile.Exists(TargetFile) then
        begin
            // VACUUM INTO не перезаписывает файлы - существующую копию не трогаем
            ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.BackupTargetExists', [TargetFile]));
            Exit(MIGRATE_EXIT_FAILED);
        end;
    end;

    Result := ExecuteWithConnection(DbFile,
        function(AConnection: TFDConnection): Integer
        var
            Migrator: TDatabaseMigrator;
        begin
            Migrator := TDatabaseMigrator.Create(AConnection, DbFile);
            try
                Migrator.CreateBackup(TargetFile);
                ConsoleWrite(TUIStateLoader.GetMessage('DB.BackupCreated',
                    [Migrator.BackupPath]));
            finally
                Migrator.Free;
            end;

            Result := MIGRATE_EXIT_OK;
        end, ConsoleDbKeyMaterial(DbFile));
end;

function ExecuteCheckDbCommand(const Params: TCmdLineParams): Integer;
var
    DbFile: string;
begin
    Result := ResolveExistingDbFile(Params.DbPath, DbFile);
    if Result <> MIGRATE_EXIT_OK then
        Exit;

    Result := ExecuteWithConnection(DbFile,
        function(AConnection: TFDConnection): Integer
        var
            Problems: TStringList;
            Query: TFDQuery;
        begin
            Problems := TStringList.Create;
            try
                Query := TFDQuery.Create(nil);
                try
                    Query.Connection := AConnection;

                    // Целостность структуры: одна строка 'ok' либо список ошибок
                    Query.SQL.Text := 'PRAGMA integrity_check';
                    Query.Open;
                    while not Query.Eof do
                    begin
                        if Query.Fields[0].AsString <> 'ok' then
                            Problems.Add(Query.Fields[0].AsString);
                        Query.Next;
                    end;

                    // Нарушения внешних ключей (висячие ссылки между таблицами)
                    Query.SQL.Text := 'PRAGMA foreign_key_check';
                    Query.Open;
                    while not Query.Eof do
                    begin
                        Problems.Add('foreign_key_check: ' + Query.Fields[0].AsString +
                            ', rowid=' + Query.Fields[1].AsString);
                        Query.Next;
                    end;
                finally
                    Query.Free;
                end;

                if Problems.Count = 0 then
                begin
                    ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.CheckOk'));
                    Result := MIGRATE_EXIT_OK;
                end
                else
                begin
                    ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.CheckFailed',
                        [Problems.Text.TrimRight]));
                    Result := MIGRATE_EXIT_INTEGRITY;
                end;
            finally
                Problems.Free;
            end;
        end, ConsoleDbKeyMaterial(DbFile));
end;

function ExecuteNewDbCommand(const Params: TCmdLineParams): Integer;
var
    Connection: TFDConnection;
    DbFile, Dir: string;
    DriverLink: TFDPhysSQLiteDriverLink;
    Script: TFDScript;
begin
    if Params.NewDB = '' then
    begin
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.NewDbNoParam'));
        Exit(MIGRATE_EXIT_NO_FILE);
    end;

    DbFile := ExpandFileName(Params.NewDB);

    // Существующую базу не трогаем - /newdb только для новых файлов
    if TFile.Exists(DbFile) then
    begin
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.NewDbAlreadyExists', [DbFile]));
        Exit(MIGRATE_EXIT_FAILED);
    end;

    Dir := TPath.GetDirectoryName(DbFile);
    if (Dir <> '') and (not TDirectory.Exists(Dir)) then
    begin
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.NewDbDirNotFound', [Dir]));
        Exit(MIGRATE_EXIT_NO_FILE);
    end;

    Result := MIGRATE_EXIT_FAILED;
    DriverLink := nil;
    Connection := nil;
    try
        DriverLink := TFDPhysSQLiteDriverLink.Create(nil);
        ApplyEngineLinkage(DriverLink);
        Connection := TFDConnection.Create(nil);
        try
            Connection.Params.Add('DriverID=SQLite');
            Connection.Params.Add('Database=' + DbFile);
            // WAL задаётся параметром: FireDAC иначе выполняет
            // "PRAGMA journal_mode = DELETE" при открытии
            Connection.Params.Add('JournalMode=WAL');
            Connection.Params.Add('LockingMode=Normal');
            Connection.Params.Add('CharacterSet=utf8');
            Connection.Connected := True;
            // Прагмы соединения - до транзакции: внутри неё synchronous
            // менять нельзя, а foreign_keys - no-op. busy_timeout - как
            // в ApplyPRAGMA в GUI (Data.Database.pas)
            Connection.ExecSQL('PRAGMA foreign_keys = ON');
            Connection.ExecSQL('PRAGMA synchronous = NORMAL');
            Connection.ExecSQL('PRAGMA busy_timeout = 1000');

            // Baseline-схема: тот же набор ресурсов, что и при создании БД
            // из GUI (TAppDatabase.InitializeDatabase); завершается
            // PRAGMA user_version = APP_DB_VERSION, отдельный раннер не нужен.
            // /nodemo исключает демо-набор - база остаётся с пустыми таблицами
            Script := TFDScript.Create(nil);
            try
                Script.Connection := Connection;
                // Ошибка statement обязана прервать скрипт исключением,
                // иначе ExecuteAll молча продолжит и закоммитит частичную
                // схему
                Script.ScriptOptions.BreakOnError := True;
                // Baseline одной транзакцией - как в GUI. foreign_keys
                // отключаем снаружи: внутри транзакции этот PRAGMA - no-op,
                // а seed грузится без проверки связей
                with Script.SQLScripts.Add do
                begin
                    SQL.Text :=
                        'BEGIN;' + sLineBreak +
                        LoadSQLResource('SCHEMA_INIT_SQL');
                    if not Params.NoDemoData then
                        SQL.Text := SQL.Text +
                            LoadSQLResource('SCHEMA_SEED_SQL');
                    SQL.Text := SQL.Text + sLineBreak + 'COMMIT;';
                end;
                Connection.ExecSQL('PRAGMA foreign_keys = OFF');
                try
                    Script.ExecuteAll;
                finally
                    try
                        Connection.ExecSQL('PRAGMA foreign_keys = ON');
                    except
                        // Восстановление foreign_keys - best effort: исключение
                        // здесь замаскировало бы исходную ошибку скрипта
                        // (консоль /newdb всё равно удаляет полусозданный файл)
                    end;
                end;
            finally
                Script.Free;
            end;

            Connection.ExecSQL('INSERT OR IGNORE INTO users (id, name) VALUES (1, ''Local User'');');

            ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.NewDbCreated',
                [DbFile, IntToStr(APP_DB_VERSION)]));
            Result := MIGRATE_EXIT_OK;
        except
            on E: Exception do
            begin
                ConsoleWrite(TUIStateLoader.GetMessage('DB.CreateError', [E.Message]));

                // Полусозданный файл не оставляем - скриптам не нужен обломок БД
                Winapi.Windows.DeleteFile(PChar(DbFile));
                Winapi.Windows.DeleteFile(PChar(DbFile + '-wal'));
                Winapi.Windows.DeleteFile(PChar(DbFile + '-shm'));
            end;
        end;
    finally
        Connection.Free;
        DriverLink.Free;
    end;
end;

procedure AppendDoctorCheck(var Checks: TArray<TDoctorCheck>;
    const AName: string; AStatus: TDoctorStatus;
    const ADetail, AFix: string);
var
    Check: TDoctorCheck;
begin
    Check := Default(TDoctorCheck);
    Check.Name := AName;
    Check.Status := AStatus;
    Check.Detail := ADetail;
    Check.Fix := AFix;
    Checks := Checks + [Check];
end;

function DoctorStatusText(AStatus: TDoctorStatus): string;
begin
    case AStatus of
        dsOk:
            Result := TUIStateLoader.GetMessage('CmdLine.DoctorOk');
        dsInfo:
            Result := TUIStateLoader.GetMessage('CmdLine.DoctorInfo');
        dsWarn:
            Result := TUIStateLoader.GetMessage('CmdLine.DoctorWarn');
    else
        Result := TUIStateLoader.GetMessage('CmdLine.DoctorFail');
    end;
end;

function DoctorExitCode(const Checks: TArray<TDoctorCheck>): Integer;
var
    I: Integer;
    HasFail, IntegrityFail, NoFileFail: Boolean;
begin
    HasFail := False;
    IntegrityFail := False;
    NoFileFail := False;

    for I := 0 to High(Checks) do
        if Checks[I].Status = dsFail then
        begin
            HasFail := True;
            if Checks[I].Name = 'db-integrity' then
                IntegrityFail := True;
            if Checks[I].Name = 'db-file' then
                NoFileFail := True;
        end;

    if IntegrityFail then
        Exit(MIGRATE_EXIT_INTEGRITY);
    if NoFileFail then
        Exit(MIGRATE_EXIT_NO_FILE);
    if HasFail then
        Exit(MIGRATE_EXIT_FAILED);

    for I := 0 to High(Checks) do
        if Checks[I].Status = dsWarn then
            Exit(DOCTOR_EXIT_WARN);
    Result := MIGRATE_EXIT_OK;
end;

function DoctorStatusJson(AStatus: TDoctorStatus): string;
begin
    // Статусы в JSON - стабильные английские идентификаторы, не зависящие
    // от языка интерфейса: потребитель не должен парсить локализованный текст
    case AStatus of
        dsOk: Result := 'ok';
        dsInfo: Result := 'info';
        dsWarn: Result := 'warning';
    else
        Result := 'fail';
    end;
end;

function DoctorChecksToJson(const Checks: TArray<TDoctorCheck>): string;
var
    Root: TJSONObject;
    Items: TJSONArray;
    I: Integer;
    Item: TJSONObject;
begin
    Root := TJSONObject.Create;
    try
        Items := TJSONArray.Create;
        for I := 0 to High(Checks) do
        begin
            Item := TJSONObject.Create;
            Item.AddPair('name', Checks[I].Name);
            Item.AddPair('status', DoctorStatusJson(Checks[I].Status));
            Item.AddPair('detail', Checks[I].Detail);
            if Checks[I].Fix <> '' then
                Item.AddPair('fix', Checks[I].Fix);
            Items.AddElement(Item);
        end;
        Root.AddPair('checks', Items);
        Result := Root.ToJSON;
    finally
        Root.Free;
    end;
end;

function CheckDoctorDatabase(Connection: TFDConnection;
    var Checks: TArray<TDoctorCheck>): Integer;
var
    Q: TFDQuery;
    Version: Integer;
    Integrity: string;
begin
    Result := MIGRATE_EXIT_OK;
    Q := TFDQuery.Create(nil);
    try
        Q.Connection := Connection;

        Q.SQL.Text := 'PRAGMA user_version';
        Q.Open;
        Version := Q.Fields[0].AsInteger;
        Q.Close;
        if Version > APP_DB_VERSION then
            AppendDoctorCheck(Checks, 'db-schema', dsFail,
                Format('Database schema v%d is newer than app v%d',
                    [Version, APP_DB_VERSION]), 'Update the application')
        else if Version < APP_DB_VERSION then
            AppendDoctorCheck(Checks, 'db-schema', dsWarn,
                Format('Database schema v%d, app expects v%d',
                    [Version, APP_DB_VERSION]), 'Run -migrate -db=<file>')
        else
            AppendDoctorCheck(Checks, 'db-schema', dsOk,
                Format('Database schema v%d', [Version]), '');

        Q.SQL.Text := 'PRAGMA integrity_check';
        Q.Open;
        Integrity := Q.Fields[0].AsString;
        Q.Close;
        if SameText(Integrity, 'ok') then
            AppendDoctorCheck(Checks, 'db-integrity', dsOk, 'integrity_check: ok', '')
        else
            AppendDoctorCheck(Checks, 'db-integrity', dsFail,
                'integrity_check: ' + Integrity, 'Restore the database from a backup');

        Q.SQL.Text := 'PRAGMA foreign_key_check';
        Q.Open;
        if Q.IsEmpty then
            AppendDoctorCheck(Checks, 'db-integrity', dsOk, 'foreign_key_check: ok', '')
        else
            AppendDoctorCheck(Checks, 'db-integrity', dsFail,
                'foreign_key_check: violations found', 'Restore the database from a backup');
    finally
        Q.Free;
    end;
end;

function BuildDoctorChecks(const Params: TCmdLineParams): TArray<TDoctorCheck>;
var
    Checks, DbChecks: TArray<TDoctorCheck>;
    SettingsPath, TemplatePath, StylesPath, DbFile, KeyMaterial, JsonText: string;
    AppVersion: string;
    Settings: TAppSettings;
    JsonValue: TJSONValue;
    VsfCount, I: Integer;
begin
    Settings := Default(TAppSettings);

    AppVersion := GetAppVersionInfo;
    if AppVersion = '' then
        AppendDoctorCheck(Checks, 'app-version', dsWarn,
            'Application version is unknown', 'Rebuild the application')
    else
        AppendDoctorCheck(Checks, 'app-version', dsInfo,
            'Version: ' + AppVersion, '');

    if DbEngineDllAvailable then
        AppendDoctorCheck(Checks, 'engine-dll', dsOk,
            'sqlite3mc_x64.dll: ' + DbEngineDllPath, '')
    else
        AppendDoctorCheck(Checks, 'engine-dll', dsWarn,
            'sqlite3mc_x64.dll not found next to exe',
            'Plain databases work; copy the DLL to enable encryption');

    SettingsPath := ResolvePath('settings.json');
    if not TFile.Exists(SettingsPath) then
        AppendDoctorCheck(Checks, 'settings', dsWarn,
            'settings.json not found', 'Start the app once or restore settings.json')
    else
    begin
        JsonText := TFile.ReadAllText(SettingsPath, TEncoding.UTF8);
        JsonValue := TJSONObject.ParseJSONValue(JsonText);
        try
            if JsonValue = nil then
                AppendDoctorCheck(Checks, 'settings', dsFail,
                    'settings.json is not valid JSON',
                    'Check settings.json.corrupt and restore settings.json')
            else
            begin
                Settings := TJsonSerializer.FromJson<TAppSettings>(JsonText);
                AppendDoctorCheck(Checks, 'settings', dsOk,
                    Format('settings.json valid, allowed applications: %d',
                        [Settings.AllowedApplications.Count]), '');
            end;
        finally
            JsonValue.Free;
        end;
    end;

    TemplatePath := ResolvePath('settings.template.json');
    if TFile.Exists(TemplatePath) then
        AppendDoctorCheck(Checks, 'settings-template', dsOk,
            'settings.template.json found', '')
    else
        AppendDoctorCheck(Checks, 'settings-template', dsWarn,
            'settings.template.json not found',
            'Restore Assets\ExeData\settings.template.json');

    StylesPath := ResolvePath('Styles', True);
    VsfCount := Length(TDirectory.GetFiles(StylesPath, '*.vsf'));
    if VsfCount > 0 then
        AppendDoctorCheck(Checks, 'styles', dsOk,
            Format('%d VCL styles found', [VsfCount]), '')
    else
        AppendDoctorCheck(Checks, 'styles', dsWarn,
            'No custom VCL styles found', 'The Windows style will be used');

    {$IFDEF SSK_NO_AI}
    AppendDoctorCheck(Checks, 'ai', dsInfo,
        'AI functions disabled in this build', '');
    {$ELSE}
    {$IFDEF SSK_PYTHON}
    AppendDoctorCheck(Checks, 'ai', dsInfo,
        Format('AI hubs configured: %d', [Settings.AISettings.Count]), '');
    {$ELSE}
    AppendDoctorCheck(Checks, 'ai', dsInfo,
        'Python integration disabled (SSK_PYTHON not defined)', '');
    {$ENDIF}
    {$ENDIF}

    if Params.DbPath <> '' then
    begin
        DbFile := ExpandFileName(Params.DbPath);
        if not TFile.Exists(DbFile) then
            AppendDoctorCheck(Checks, 'db-file', dsFail,
                'Database file not found: ' + DbFile, 'Check the -db path')
        else
        begin
            KeyMaterial := DbKeyMaterial(GetDbProfile(Settings, DbFile));
            if KeyMaterial = '' then
                KeyMaterial := DbKeyMaterial(Settings.Db);
            if ExecuteWithConnection(DbFile,
                function(AConnection: TFDConnection): Integer
                begin
                    Result := CheckDoctorDatabase(AConnection, DbChecks);
                end, KeyMaterial) = MIGRATE_EXIT_OK then
            begin
                for I := 0 to High(DbChecks) do
                    AppendDoctorCheck(Checks, DbChecks[I].Name, DbChecks[I].Status,
                        DbChecks[I].Detail, DbChecks[I].Fix);
            end
            else
                AppendDoctorCheck(Checks, 'db-open', dsFail,
                    'Failed to open database: ' + DbFile,
                    'Check the -db path and the encryption key');
        end;
    end;

    Result := Checks;
end;

function ExecuteDoctorCommand(const Params: TCmdLineParams): Integer;
var
    Checks: TArray<TDoctorCheck>;
    I, FailCount, WarnCount: Integer;
    Line: string;
begin
    Checks := BuildDoctorChecks(Params);

    if Params.Json then
        ConsoleWrite(DoctorChecksToJson(Checks))
    else
    begin
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.DoctorTitle'));
        for I := 0 to High(Checks) do
        begin
            Line := Format('%s  %s: %s', [DoctorStatusText(Checks[I].Status),
                Checks[I].Name, Checks[I].Detail]);
            ConsoleWrite(Line);
            if Checks[I].Fix <> '' then
                ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.DoctorFix',
                    [Checks[I].Fix]));
        end;

        FailCount := 0;
        WarnCount := 0;
        for I := 0 to High(Checks) do
        begin
            if Checks[I].Status = dsFail then
                Inc(FailCount);
            if Checks[I].Status = dsWarn then
                Inc(WarnCount);
        end;
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.DoctorSummary',
            [Length(Checks), FailCount, WarnCount]));
    end;

    Result := DoctorExitCode(Checks);
end;

function ResolveCliUserID(AConnection: TFDConnection;
    const AUserName: string): Integer;
var
    Users: TUserRepository;
    Found: TArray<TUserDTO>;
begin
    Result := 0; // 0 = все рабочие пространства (как в GUI без -user)
    if AUserName = '' then
        Exit;

    // Сначала пробуем числовой ID: это удобно для скриптов
    Result := StrToIntDef(AUserName, -1);
    if Result >= 0 then
        Exit;

    Users := TUserRepository.Create(AConnection);
    try
        Found := Users.GetByName(AUserName);
        if Length(Found) > 0 then
            Result := Found[0].ID
        else
            Result := -1;
    finally
        Users.Free;
    end;
end;

function SnippetsToJson(const Snippets: TArray<TSnippetDTO>;
    AIncludeContent: Boolean): string;
var
    Arr: TJSONArray;
    Obj: TJSONObject;
    Tags: TJSONArray;
    I, J: Integer;
begin
    Arr := TJSONArray.Create;
    try
        for I := 0 to High(Snippets) do
        begin
            Obj := TJSONObject.Create;
            Arr.AddElement(Obj);
            Obj.AddPair('id', TJSONNumber.Create(Snippets[I].ID));
            Obj.AddPair('title', Snippets[I].Title);
            Obj.AddPair('language', Snippets[I].Language);
            Obj.AddPair('categoryId', TJSONNumber.Create(Snippets[I].CategoryID));
            Obj.AddPair('createdAt', TJSONNumber.Create(Snippets[I].CreatedAt));
            Obj.AddPair('updatedAt', TJSONNumber.Create(Snippets[I].UpdatedAt));
            if AIncludeContent then
            begin
                Obj.AddPair('content', Snippets[I].Content);
                Obj.AddPair('comment', Snippets[I].Comment);
            end;
            Tags := TJSONArray.Create;
            Obj.AddPair('tags', Tags);
            for J := 0 to High(Snippets[I].Tags) do
                Tags.Add(Snippets[I].Tags[J].Name);
        end;
        Result := Arr.ToJSON;
    finally
        Arr.Free;
    end;
end;

function TranscriptKindName(AKind: TTranscriptKind): string;
begin
    case AKind of
        tlText: Result := 'text';
        tlEnter: Result := 'enter';
        tlSleep: Result := 'sleep';
        tlInput: Result := 'input';
        tlConfirm: Result := 'confirm';
        tlSendKey: Result := 'sendKey';
        tlValue: Result := 'value';
        tlClearLine: Result := 'clearLine';
        tlKeyDelay: Result := 'keyDelay';
        tlWarning: Result := 'warning';
        tlLocal: Result := 'local';
    else
        Result := 'unknown';
    end;
end;

function MacroInputTypeName(AInputType: TMacroInputType): string;
begin
    case AInputType of
        mitString: Result := 'string';
        mitNumber: Result := 'number';
        mitHex: Result := 'hex';
        mitFloat: Result := 'float';
        mitPassword: Result := 'password';
        mitDate: Result := 'date';
        mitTime: Result := 'time';
        mitDateTime: Result := 'datetime';
        mitConfirm: Result := 'confirm';
        mitSelect: Result := 'select';
    else
        Result := '';
    end;
end;

function RunDryRunToJson(const Snippet: TSnippetDTO;
    const Transcript: TArray<TTranscriptLine>;
    const UnknownCommands: TArray<string>): string;
var
    Root, SnippetObj, PolicyObj, StepObj, WarningObj: TJSONObject;
    TranscriptArr, WarningsArr, ErrorsArr, RulesArr: TJSONArray;
    WarningKeys: TList<string>;
    Line: TTranscriptLine;
    Unknown: string;
    MacroText, DetailText: string;
    IsPassword: Boolean;

    procedure AddWarning(const ACode, AMacro: string);
    var
        Key: string;
    begin
        Key := ACode + #0 + AMacro;
        if WarningKeys.IndexOf(Key) >= 0 then
            Exit;
        WarningKeys.Add(Key);
        WarningObj := TJSONObject.Create;
        WarningsArr.AddElement(WarningObj);
        WarningObj.AddPair('code', ACode);
        WarningObj.AddPair('macro', AMacro);
    end;

begin
    Root := TJSONObject.Create;
    WarningKeys := TList<string>.Create;
    try
        Root.AddPair('format', 'ssk-run-dry-run');
        Root.AddPair('version', TJSONNumber.Create(1));
        Root.AddPair('generator', 'SSHSnippetsKeeper');

        SnippetObj := TJSONObject.Create;
        Root.AddPair('snippet', SnippetObj);
        SnippetObj.AddPair('id', TJSONNumber.Create(Snippet.ID));
        SnippetObj.AddPair('title', Snippet.Title);
        SnippetObj.AddPair('categoryId', TJSONNumber.Create(Snippet.CategoryID));
        SnippetObj.AddPair('language', Snippet.Language);

        Root.AddPair('dryRun', TJSONBool.Create(True));

        TranscriptArr := TJSONArray.Create;
        Root.AddPair('transcript', TranscriptArr);
        WarningsArr := TJSONArray.Create;
        Root.AddPair('warnings', WarningsArr);

        for Line in Transcript do
        begin
            IsPassword := (Line.Kind = tlInput) and (Line.InputType = mitPassword);
            if IsPassword then
            begin
                // В macro может быть значение по умолчанию - его тоже прячем
                MacroText := '[redacted]';
                DetailText := '[redacted]';
            end
            else
            begin
                MacroText := Line.Macro;
                DetailText := Line.Detail;
            end;

            StepObj := TJSONObject.Create;
            TranscriptArr.AddElement(StepObj);
            StepObj.AddPair('kind', TranscriptKindName(Line.Kind));
            StepObj.AddPair('macro', MacroText);
            StepObj.AddPair('name', Line.Name);
            StepObj.AddPair('detail', DetailText);
            StepObj.AddPair('inputType', MacroInputTypeName(Line.InputType));
            StepObj.AddPair('warning', Line.Warning);

            if Line.Warning <> '' then
                AddWarning(Line.Warning, Line.Macro);
        end;

        for Unknown in UnknownCommands do
            AddWarning(DRY_RUN_WARN_UNKNOWN, Unknown);

        // Место под проверку целевых окон зарезервировано в контракте с первого дня
        PolicyObj := TJSONObject.Create;
        Root.AddPair('targetPolicy', PolicyObj);
        PolicyObj.AddPair('decision', 'unknown');
        PolicyObj.AddPair('reason', '');
        RulesArr := TJSONArray.Create;
        PolicyObj.AddPair('matchedRules', RulesArr);

        ErrorsArr := TJSONArray.Create;
        Root.AddPair('errors', ErrorsArr);

        Result := Root.ToJSON;
    finally
        WarningKeys.Free;
        Root.Free;
    end;
end;

function ExecuteDataCommand(const Params: TCmdLineParams;
    AAction: TFunc<TFDConnection, Integer, Integer>): Integer;
var
    DbFile: string;
    UserName: string;
begin
    Result := ResolveExistingDbFile(Params.DbPath, DbFile);
    if Result <> MIGRATE_EXIT_OK then
        Exit;

    Result := ExecuteWithConnection(DbFile,
        function(AConnection: TFDConnection): Integer
        var
            UserID: Integer;
        begin
            if Params.ExportAudit and
                (Integer(AConnection.ExecSQLScalar('PRAGMA user_version')) > APP_DB_VERSION) then
                Exit(MIGRATE_EXIT_NEWER_SCHEMA);
            UserID := ResolveCliUserID(AConnection, Params.UserName);
            if UserID < 0 then
            begin
                ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.UserNotFound',
                    [Params.UserName]));
                Exit(MIGRATE_EXIT_NO_FILE);
            end;
            Result := AAction(AConnection, UserID);
        end, ConsoleDbKeyMaterial(DbFile));
end;

function ExecuteListCommand(const Params: TCmdLineParams): Integer;
begin
    Result := ExecuteDataCommand(Params,
        function(AConnection: TFDConnection; AUserID: Integer): Integer
        var
            Repo: TSnippetRepository;
            Snippets: TArray<TSnippetDTO>;
        begin
            Repo := TSnippetRepository.Create(AConnection);
            try
                Snippets := Repo.GetAll(AUserID);
                ConsoleWrite(SnippetsToJson(Snippets, False));
            finally
                Repo.Free;
            end;
            Result := MIGRATE_EXIT_OK;
        end);
end;

function ExecuteHostsCommand(const Params: TCmdLineParams): Integer;
begin
    Result := ExecuteDataCommand(Params,
        function(AConnection: TFDConnection; AUserID: Integer): Integer
        var
            Query: TFDQuery;
            Items: TJSONArray;
            Item: TJSONObject;
        begin
            if Integer(AConnection.ExecSQLScalar('PRAGMA user_version')) < 15 then
            begin
                ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.HostsNeedMigration'));
                Exit(MIGRATE_EXIT_FAILED);
            end;
            Query := TFDQuery.Create(nil);
            try
                Query.Connection := AConnection;
                Query.SQL.Text := 'SELECT id, user_id, name, hostname, port, env FROM hosts';
                if AUserID > 0 then
                    Query.SQL.Add('WHERE user_id = :user_id');
                Query.SQL.Add('ORDER BY name COLLATE NOCASE, id');
                if AUserID > 0 then
                    Query.ParamByName('user_id').AsInteger := AUserID;
                Query.Open;
                Items := TJSONArray.Create;
                try
                    while not Query.Eof do
                    begin
                        Item := TJSONObject.Create;
                        Items.AddElement(Item);
                        Item.AddPair('id', TJSONNumber.Create(Query.FieldByName('id').AsLargeInt));
                        Item.AddPair('userId', TJSONNumber.Create(Query.FieldByName('user_id').AsInteger));
                        Item.AddPair('name', TJSONString.Create(Query.FieldByName('name').AsString));
                        Item.AddPair('hostname', TJSONString.Create(Query.FieldByName('hostname').AsString));
                        Item.AddPair('port', TJSONNumber.Create(Query.FieldByName('port').AsInteger));
                        Item.AddPair('env', TJSONString.Create(Query.FieldByName('env').AsString));
                        Query.Next;
                    end;
                    ConsoleWrite(Items.ToJSON);
                finally
                    Items.Free;
                end;
            finally
                Query.Free;
            end;
            Result := MIGRATE_EXIT_OK;
        end);
end;

function ExecuteSearchCommand(const Params: TCmdLineParams): Integer;
var
    QueryText: string;
begin
    QueryText := Trim(Params.SearchQuery);
    if QueryText = '' then
    begin
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.NoSearchQuery'));
        Exit(MIGRATE_EXIT_FAILED);
    end;

    Result := ExecuteDataCommand(Params,
        function(AConnection: TFDConnection; AUserID: Integer): Integer
        var
            Repo: TSnippetRepository;
            Parsed: TStructuredQuery;
            Snippets: TArray<TSnippetDTO>;
        begin
            Repo := TSnippetRepository.Create(AConnection);
            try
                Parsed := TQueryLanguageParser.Parse(QueryText);
                if Parsed.IsEmpty then
                    Snippets := nil
                else if Parsed.HasStructuredFilters then
                    Snippets := Repo.SearchAdvanced(Parsed, Params.UseFTS, AUserID)
                else if Params.UseFTS then
                    Snippets := Repo.SearchByMaskFTS(QueryText, AUserID)
                else
                    Snippets := Repo.SearchByMaskSimple(QueryText, AUserID);

                // -limit ограничивает число результатов (0 = без ограничения)
                if (Params.Limit > 0) and (Length(Snippets) > Params.Limit) then
                    SetLength(Snippets, Params.Limit);

                ConsoleWrite(SnippetsToJson(Snippets, True));
            finally
                Repo.Free;
            end;
            Result := MIGRATE_EXIT_OK;
        end);
end;

function ExecuteExportCommand(const Params: TCmdLineParams): Integer;
var
    ExportFile: string;
begin
    ExportFile := ExpandFileName(Params.ExportPath);

    Result := ExecuteDataCommand(Params,
        function(AConnection: TFDConnection; AUserID: Integer): Integer
        var
            Repo: TSnippetRepository;
            Snippets: TArray<TSnippetDTO>;
            Root: TJSONObject;
            Arr: TJSONArray;
            Obj: TJSONObject;
            I, J: Integer;
        begin
            Repo := TSnippetRepository.Create(AConnection);
            try
                Snippets := Repo.GetAll(AUserID);
            finally
                Repo.Free;
            end;

            Root := TJSONObject.Create;
            try
                Arr := TJSONArray.Create;
                Root.AddPair('snippets', Arr);
                for I := 0 to High(Snippets) do
                begin
                    Obj := TJSONObject.Create;
                    Arr.AddElement(Obj);
                    Obj.AddPair('id', TJSONNumber.Create(Snippets[I].ID));
                    Obj.AddPair('title', Snippets[I].Title);
                    Obj.AddPair('content', Snippets[I].Content);
                    Obj.AddPair('comment', Snippets[I].Comment);
                    Obj.AddPair('language', Snippets[I].Language);
                    Obj.AddPair('categoryId', TJSONNumber.Create(Snippets[I].CategoryID));
                    Obj.AddPair('createdAt', TJSONNumber.Create(Snippets[I].CreatedAt));
                    Obj.AddPair('updatedAt', TJSONNumber.Create(Snippets[I].UpdatedAt));
                    Obj.AddPair('tags', TJSONArray.Create);
                    for J := 0 to High(Snippets[I].Tags) do
                        TJSONArray(Obj.GetValue('tags')).Add(Snippets[I].Tags[J].Name);
                end;
                Root.AddPair('format', 'ssk-cli-export');
                Root.AddPair('version', TJSONNumber.Create(1));
                Root.AddPair('generator', 'SSHSnippetsKeeper');
                Root.AddPair('exportedAt', TJSONNumber.Create(
                    DateTimeToUnix(Now, False)));

                try
                    TFile.WriteAllText(ExportFile, Root.ToJSON, TEncoding.UTF8);
                    ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.ExportDone',
                        [ExportFile, IntToStr(Length(Snippets))]));
                except
                    on E: Exception do
                    begin
                        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.ExportFailed',
                            [E.Message]));
                        Exit(MIGRATE_EXIT_FAILED);
                    end;
                end;
            finally
                Root.Free;
            end;
            Result := MIGRATE_EXIT_OK;
        end);
end;

function ExecuteExportAuditCommand(const Params: TCmdLineParams): Integer;
begin
    if (Params.AuditExportPath = '') or Params.InvalidAuditFilter or
        ((Params.AuditTo > 0) and (Params.AuditFrom > Params.AuditTo)) or
        ((Params.AuditStatus <> '') and not RunStatusIsKnown(Params.AuditStatus)) then
    begin
        ConsoleWrite('Invalid audit export path or filter.');
        Exit(MIGRATE_EXIT_FAILED);
    end;

    Result := ExecuteDataCommand(Params,
        function(AConnection: TFDConnection; AUserID: Integer): Integer
        var
            Filter: TRunAuditFilter;
            Repo: TRunAuditRepository;
            Runs: TArray<TRunAuditRecord>;
            Run: TRunAuditRecord;
            Root, Item: TJSONObject;
            Items: TJSONArray;
            Bytes: TBytes;
            Handle: THandle;
            Written: DWORD;
        begin
            if Integer(AConnection.ExecSQLScalar('PRAGMA user_version')) < 16 then
            begin
                ConsoleWrite('Audit export requires schema V016 or newer. Use -migrate first.');
                Exit(MIGRATE_EXIT_FAILED);
            end;

            Filter := Default(TRunAuditFilter);
            Filter.UserID := AUserID;
            Filter.FromEpoch := Params.AuditFrom;
            Filter.ToEpoch := Params.AuditTo;
            Filter.HostName := Params.AuditHost;
            Filter.HasStatus := Params.AuditStatus <> '';
            Filter.Status := RunStatusFromText(Params.AuditStatus);
            Repo := TRunAuditRepository.Create(AConnection);
            try
                Runs := Repo.Query(Filter);
            finally
                Repo.Free;
            end;

            Root := TJSONObject.Create;
            try
                Root.AddPair('format', 'ssk-audit-export');
                Root.AddPair('version', TJSONNumber.Create(1));
                Items := TJSONArray.Create;
                Root.AddPair('runs', Items);
                for Run in Runs do
                begin
                    Item := TJSONObject.Create;
                    Items.AddElement(Item);
                    Item.AddPair('id', TJSONNumber.Create(Run.ID));
                    Item.AddPair('snippetId', TJSONNumber.Create(Run.SnippetID));
                    Item.AddPair('snippetTitle', TJSONString.Create(Run.SnippetTitle));
                    Item.AddPair('userId', TJSONNumber.Create(Run.UserID));
                    Item.AddPair('userName', TJSONString.Create(Run.UserName));
                    Item.AddPair('hostId', TJSONNumber.Create(Run.HostID));
                    Item.AddPair('hostName', TJSONString.Create(Run.HostName));
                    Item.AddPair('runAt', TJSONNumber.Create(Run.RunAt));
                    Item.AddPair('startedAt', TJSONNumber.Create(Run.StartedAt));
                    Item.AddPair('durationMs', TJSONNumber.Create(Run.DurationMs));
                    Item.AddPair('mode', RunModeToText(Run.Mode));
                    Item.AddPair('status', RunStatusToText(Run.Status));
                    Item.AddPair('commandSnapshot', TJSONString.Create(Run.CommandSnapshot));
                    Item.AddPair('targetWindowClass', TJSONString.Create(Run.TargetWindowClass));
                    Item.AddPair('targetWindowTitle', TJSONString.Create(Run.TargetWindowTitle));
                    Item.AddPair('error', TJSONString.Create(Run.Error));
                    if Run.LocalExitCodeSet then
                        Item.AddPair('localExitCode', TJSONNumber.Create(Run.LocalExitCode))
                    else
                        Item.AddPair('localExitCode', TJSONNull.Create);
                    Item.AddPair('chainId', TJSONNumber.Create(Run.ChainID));
                    Item.AddPair('chainStep', TJSONNumber.Create(Run.ChainStep));
                end;
                Bytes := TEncoding.UTF8.GetBytes(Root.ToJSON);
            finally
                Root.Free;
            end;

            Handle := CreateFile(PChar(ExpandFileName(Params.AuditExportPath)),
                GENERIC_WRITE, 0, nil, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, 0);
            if Handle = INVALID_HANDLE_VALUE then
                RaiseLastOSError;
            try
                if not WriteFile(Handle, Bytes[0], Length(Bytes), Written, nil) then
                    RaiseLastOSError;
                if Written <> DWORD(Length(Bytes)) then
                    raise EWriteError.Create('Incomplete audit export.');
            finally
                CloseHandle(Handle);
            end;
            Result := MIGRATE_EXIT_OK;
        end);
end;

function ExecuteRunCommand(const Params: TCmdLineParams): Integer;
begin
    if Params.RunSnippetID <= 0 then
    begin
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.RunInvalidID'));
        Exit(MIGRATE_EXIT_FAILED);
    end;

    if not Params.DryRun then
    begin
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.RunDryRunRequired'));
        Exit(MIGRATE_EXIT_FAILED);
    end;

    Result := ExecuteDataCommand(Params,
        function(AConnection: TFDConnection; AUserID: Integer): Integer
        var
            Repo: TSnippetRepository;
            Snippet: TSnippetDTO;
            Engine: TMacroEngine;
            Context: TMacroContext;
            Transcript: TArray<TTranscriptLine>;
            Unknown: TArray<string>;
        begin
            Repo := TSnippetRepository.Create(AConnection);
            try
                Snippet := Repo.GetById(Params.RunSnippetID);
            finally
                Repo.Free;
            end;

            if Snippet.ID <> Params.RunSnippetID then
            begin
                ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.RunSnippetNotFound',
                    [IntToStr(Params.RunSnippetID)]));
                Exit(MIGRATE_EXIT_FAILED);
            end;

            if (AUserID > 0) and (Snippet.UserID <> AUserID) then
            begin
                ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.RunSnippetForbidden',
                    [IntToStr(Params.RunSnippetID)]));
                Exit(MIGRATE_EXIT_FAILED);
            end;

            Context := TMacroContext.Create;
            try
                // Минимальный контекст: никакого Executor и OnRecordRun.
                // DryRunTranscript только вычисляет шаги, ничего не печатает
                // и не меняет статистику запусков.
                Context.DryRun := True;
                Context.SnippetID := Snippet.ID;
                Context.UserID := AUserID;
                Context.LocalOptions := MakeDefaultLocalOptions;
                Context.OnInput :=
                    function(const APrompt: string): string
                    begin
                        Result := '';
                    end;
                Context.OnConfirm :=
                    function(const APrompt: string): Boolean
                    begin
                        Result := True;
                    end;
                Context.OnBatchInput :=
                    function(const AParams: TArray<TMacroParamDescriptor>;
                        out Values: TArray<string>): Boolean
                    var
                        J: Integer;
                    begin
                        SetLength(Values, Length(AParams));
                        for J := 0 to High(AParams) do
                            Values[J] := AParams[J].DefaultValue;
                        Result := True;
                    end;

                Engine := TMacroEngine.Create;
                try
                    Transcript := Engine.DryRunTranscript(Snippet.Content, Context);
                    Unknown := Engine.ValidateCommands(Snippet.Content);
                finally
                    Engine.Free;
                end;

                ConsoleWrite(RunDryRunToJson(Snippet, Transcript, Unknown));
            finally
                Context.Free;
            end;

            Result := MIGRATE_EXIT_OK;
        end);
end;

function ExecuteCheckDenyCommand(const Params: TCmdLineParams): Integer;
var
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
    Matches: TArray<TDenyPolicyMatch>;
    Match: TDenyPolicyMatch;
    ErrorText, RuleLabel, RuleNames: string;
begin
    if not FileExists(Params.CheckDenyFile) then
    begin
        if Params.Json then
            ConsoleWrite(TDenyPolicyService.CheckToJson(Params.CheckDenyFile,
                Default(TDenyRuleSet), Params.CheckDenyTitle,
                ['file not found: ' + Params.CheckDenyFile]))
        else
            ConsoleWrite(TUIStateLoader.GetMessage(
                'CmdLine.CheckDenyFileNotFound', [Params.CheckDenyFile]));
        Exit(MIGRATE_EXIT_NO_FILE);
    end;

    if not TDenyPolicyService.LoadFromFile(Params.CheckDenyFile, Policy, Errors) then
    begin
        if Params.Json then
            ConsoleWrite(TDenyPolicyService.CheckToJson(Params.CheckDenyFile,
                Policy, Params.CheckDenyTitle, Errors))
        else
        begin
            ConsoleWrite(TUIStateLoader.GetMessage(
                'CmdLine.CheckDenyInvalid', [Params.CheckDenyFile]));
            for ErrorText in Errors do
                ConsoleWrite('  ' + ErrorText);
        end;
        Exit(MIGRATE_EXIT_FAILED);
    end;

    if Params.Json then
    begin
        // blocked вычисляется внутри CheckToJson; exit code от него не зависит
        ConsoleWrite(TDenyPolicyService.CheckToJson(Params.CheckDenyFile,
            Policy, Params.CheckDenyTitle, Errors));
        Exit(MIGRATE_EXIT_OK);
    end;

    if TDenyPolicyService.TestTitle(Params.CheckDenyTitle, Policy.Rules, Matches) then
    begin
        RuleNames := '';
        for Match in Matches do
        begin
            if Match.Name <> '' then
                RuleLabel := Match.Name
            else
                RuleLabel := Match.Pattern;
            if RuleNames <> '' then
                RuleNames := RuleNames + ', ';
            RuleNames := RuleNames + RuleLabel;
        end;
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.CheckDenyBlocked',
            [Params.CheckDenyTitle, RuleNames]));
    end
    else
        ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.CheckDenyAllowed',
            [Params.CheckDenyTitle]));

    Result := MIGRATE_EXIT_OK;
end;

function ExecuteHelpCommand: Integer;
begin
    ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.HelpTitle'));
    ConsoleWrite('');
    ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.HelpText'));
    Result := MIGRATE_EXIT_OK;
end;

function ExecuteVersionCommand: Integer;
var
    AppVersion: string;
begin
    AppVersion := GetAppVersionInfo;
    if AppVersion = '' then
        AppVersion := 'unknown';

    ConsoleWrite(TUIStateLoader.GetMessage('CmdLine.Version', [AppVersion]));
    Result := MIGRATE_EXIT_OK;
end;

function ExecuteMaintenanceCommand(const Params: TCmdLineParams): Integer;
begin
    // Подключаемся к консоли родительского процесса (cmd/PowerShell),
    // чтобы скрипты и автодеплой видели текст; из Проводника вывод тихий
    AttachConsole(ATTACH_PARENT_PROCESS);

    // Безобидные информационные команды первыми, меняющие данные - после
    if Params.Help then
        Exit(ExecuteHelpCommand);
    if Params.Version then
        Exit(ExecuteVersionCommand);
    if Params.Doctor then
        Exit(ExecuteDoctorCommand(Params));
    // Проверка deny-политики не открывает БД: файл читается целиком
    if Params.CheckDenyFile <> '' then
        Exit(ExecuteCheckDenyCommand(Params));
    if Params.RunSnippetID <> 0 then
        Exit(ExecuteRunCommand(Params));
    if Params.List then
        Exit(ExecuteListCommand(Params));
    if Params.Hosts then
        Exit(ExecuteHostsCommand(Params));
    if Params.SearchQuery <> '' then
        Exit(ExecuteSearchCommand(Params));
    if Params.ExportAudit then
        Exit(ExecuteExportAuditCommand(Params));
    if Params.ExportPath <> '' then
        Exit(ExecuteExportCommand(Params));
    if Params.NewDB <> '' then
        Exit(ExecuteNewDbCommand(Params));
    if Params.Migrate then
        Exit(ExecuteMigrateCommand(Params));
    if Params.Backup then
        Exit(ExecuteBackupCommand(Params));
    if Params.CheckDB then
        Exit(ExecuteCheckDbCommand(Params));

    Result := MIGRATE_EXIT_OK;
end;

end.
