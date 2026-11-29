unit Core.Interfaces.Settings;

interface

uses
    Common.ArrayRecord,
    System.Classes
    ;

const
    // Допустимые значения узла Db настроек шифрования БД
    DB_ENCRYPTION_NONE = 'none';
    DB_ENCRYPTION_AES256 = 'aes256';
    DB_KEYMODE_DPAPI = 'dpapi';
    DB_KEYMODE_PASSPHRASE = 'passphrase';

    // Режим показа лаунчера баз при старте программы
    LAUNCHER_SHOW_NEVER = 'never';
    LAUNCHER_SHOW_ALWAYS = 'always';
    LAUNCHER_SHOW_IF_MULTIPLE = 'ifMultiple';

    // Максимальная длина списка недавних баз данных
    RECENT_DATABASES_LIMIT = 10;

    HISTORY_SOURCE_ARCHIVE = 'archive';
    HISTORY_SOURCE_RSYNC = 'rsync';

    // LOCAL-макрос: режимы вывода. stdout сохраняет прежнее поведение
    // (stderr игнорируется), stderr добавляет поток ошибок, jsonCompact
    // схлопывает многострочный JSON в одну строку перед печатью
    LOCAL_MODE_STDOUT = 'stdout';
    LOCAL_MODE_STDERR = 'stderr';
    LOCAL_MODE_JSON = 'json';
    DEFAULT_LOCAL_TIMEOUT_MS = 30000;
    DEFAULT_LOCAL_MAX_OUTPUT_BYTES = 65536;
    MIN_LOCAL_TIMEOUT_MS = 100;
    MAX_LOCAL_TIMEOUT_MS = 600000;
    MIN_LOCAL_OUTPUT_BYTES = 1024;
    MAX_LOCAL_OUTPUT_BYTES = 10485760;

type
    // Domain Models настроек
    THelpButton = record
        HoverDelay: Integer;
        FadeDuration: Integer;
    end;

    THelp = record
        HelpButton: THelpButton;
    end;

    TUISettings = record
        Help: THelp;
        VCLStyle: string;
        // Видимость колонок списка сниппетов (битовая маска):
        // bit0 = «Язык» (Tag 3), bit1 = «Последний запуск» (Tag 2),
        // bit2 = «Последнее изменение» (Tag 4); «Название» (Tag 1) видна всегда
        SnippetListColumns: Integer;
        // Маркер инициализации: False = старый settings.json без маски колонок
        SnippetListColumnsDefined: Boolean;
        // Последнее выбранное рабочее пространство (cbUser): 0 = «Все пространства».
        // Восстанавливается при загрузке БД; несуществующий ID молча даёт «Все»
        LastWorkspaceID: Integer;
    end;

    TWindowHelperNode = record
        ActivationDelay: Integer;
        SetFocusDelay: Integer;
        KeyPressInterval: Integer;
    end;

    // Профиль разрешения приложения: exe-имя плюс опциональные фильтры окон.
    // Пустые фильтры = пропускаются любые окна процесса (старое поведение)
    TAllowedApplicationsItem = record
        ExeName: string;
        Enabled: Boolean;
        // Окно разрешено, только если заголовок совпадает с этим regex (пусто = любой)
        TitleIncludeRegex: string;
        // Окно блокируется, если заголовок совпадает с этим regex
        TitleExcludeRegex: string;
        // Классы окон (GetClassName), которые разрешено вводить (пусто = любые)
        WindowClasses: TArray<string>;
    end;

    // Глобальное правило запрета ввода по заголовку окна. Проверяется
    // поверх всех профилей: совпадение с любым включённым правилом
    // блокирует ввод независимо от include/exclude конкретного профиля
    TGlobalTitleDenyRule = record
        Name: string;            // Человекочитаемое имя (пусто = показывается Pattern)
        Pattern: string;         // Regex заголовка окна
        CaseSensitive: Boolean;  // False = сравнение без учёта регистра
        Enabled: Boolean;
    end;

    // Именованный шаблон deny-правил: копия набора правил для повторного
    // использования в конструкторе. Активный набор не связан с текущими
    // GlobalTitleDenyRules: шаблон - только заготовка для редактора
    TDenyRuleSet = record
        Name: string;                          // Уникальное имя шаблона
        Rules: TArray<TGlobalTitleDenyRule>;   // Копия правил на момент сохранения
    end;

    TAIParams = record
        Temperature: Single;
        MaxOutputTokens: Integer;
        Content: string;
        ReasoningEffort: string;
    end;

    TAIItem = record
        Name: string;
        APIKey: string;
        Folder: string;
        Model: string;
        Agent: string;
        Params: TAIParams;
    end;

    TAIHub = record
        Name: string;
        URL: string;
        Comment: string;
        Items: TArrayRecord<TAIItem>;
    end;

    // Структура предустановок Chmod
    TChmodPreset = record
        Name: string;
        OctalBits: Integer; // Например 755 или 644
        IsDir: Boolean;     // Нужно ли ставить галку "Это директория"
    end;

    // Элемент истории с весом
    THistoryItem = record
        Value: string;
        UseCount: Integer;
        SourceId: string;
    end;

    // Пользовательская предустановка конструктора rsync
    TRsyncPreset = record
        Name: string;
        Mode: Integer;        // 0=local, 1=push, 2=pull
        Flags: string;        // Токены через ';'; value-флаги несут значение:
                              // '--bwlimit=10000;--delete'
        Exclude: string;      // Содержимое mExclude (строки через CRLF)
        Include: string;      // Содержимое mInclude (строки через CRLF)
        Extra: string;        // Дополнительные аргументы
    end;

    // Структура предустановок архиватора
    TArchivePreset = record
        Name: string;
        FormatIndex: Integer; // 0=zip, 1=tar.gz, 2=tar.bz2, 3=tar.xz, 4=7z
        ExcludeMask: string;
        MaxCompression: Boolean;
    end;

    // Конфигурация одной горячей клавиши
    THotkeyConfig = record
        Modifiers: Cardinal; // Битмаска Win32 MOD_ALT, MOD_CONTROL, MOD_SHIFT, MOD_WIN
        Key: Cardinal;       // Virtual Key Code (например, VK_Q или Ord('Q'))
        Enabled: Boolean;
    end;

    // Настройки всех глобальных горячих клавиш программы
    THotkeySettings = record
        QuickSearch: THotkeyConfig; // HUD Быстрого поиска (Alt + Q)
        PasswordGen: THotkeyConfig; // Генератор паролей (Ctrl + Alt + G)
        RepeatLast: THotkeyConfig;  // Повтор последнего сниппета (Alt + V)
        FavoriteSlots: THotkeyConfig; // Слоты избранного 1..0: используются Modifiers и Enabled, Key игнорируется
    end;

    // В настройках храним только измененные юзером шорткаты
    TCustomShortCut = record
        ActionName: string;
        ShortCutValue: Integer;
    end;

    // Автобэкап БД при открытии (auto_*.bak рядом с файлом БД)
    TBackupSettings = record
        // Автобэкап включён
        Enabled: Boolean;
        // Минимальный интервал между копиями, секунды (3600 = 1ч, 86400 = сутки)
        IntervalSeconds: Integer;
        // Сколько последних копий хранится (ротация)
        Keep: Integer;
    end;

    // Шифрование БД: AES-256 через FireDAC. KeyMode выбирает источник
    // ключа: dpapi - ключ БД защищён DPAPI этой машины (без фразы),
    // passphrase - ключ БД производный от парольной фразы пользователя
    TDbSecuritySettings = record
        // DB_ENCRYPTION_NONE | DB_ENCRYPTION_AES256
        Encryption: string;
        // DB_KEYMODE_DPAPI | DB_KEYMODE_PASSPHRASE
        KeyMode: string;
        // Мастер-ключ БД (base64 от 32 байт). В памяти хранится открытым
        // текстом, на диск пишется только под DPAPI (dpapi:...) - как APIKey
        Key: string;
        // Соль KDF (base64 от 16 байт) для деривации ключа из парольной
        // фразы (KeyMode = passphrase). Не секрет, на диск пишется открытым
        Salt: string;
        // passphrase: True = производный ключ сохраняется под DPAPI в Key
        // (перезапуск без ввода фразы), False = фраза запрашивается при
        // каждом старте, Key на диске не хранится
        RememberKey: Boolean;
        // True = диалог предложения включить шифрование при первом запуске
        // уже показывался и больше не повторяется
        FirstRunPromptDone: Boolean;
        // Маркер инициализации: False = старый settings.json без узла Db
        DbDefined: Boolean;
    end;

    // Безопасность конкретной базы: ключ привязан к файлу по нормализованному
    // пути. Снимает конфликт «один глобальный слот Db на все базы»: ключи
    // разных файлов не подменяют друг друга. Узел Db остаётся для флага
    // первого запуска и плавной миграции старых установок
    TDbSecurityProfile = record
        // Нормализованный полный путь файла БД (ExpandFileName + lowercase)
        Path: string;
        // DB_KEYMODE_DPAPI | DB_KEYMODE_PASSPHRASE
        KeyMode: string;
        // Мастер-ключ БД (base64 от 32 байт). В памяти хранится открытым
        // текстом, на диск пишется только под DPAPI (dpapi:...)
        Key: string;
        // Соль KDF (base64 от 16 байт) для KeyMode = passphrase
        Salt: string;
        // passphrase: True = производный ключ сохраняется в Key,
        // False = фраза запрашивается при каждом открытии
        RememberKey: Boolean;
    end;

    TLocalSettings = record
        TimeoutMs: Integer;
        MaxOutputBytes: Integer;
        Mode: string;
        // Маркер инициализации: False = старый settings.json без узла Local
        Defined: Boolean;
    end;

    TAppSettings = record
        UISettings: TUISettings;
        WindowHelper: TWindowHelperNode;
        AllowedApplications: TArrayRecord<TAllowedApplicationsItem>;
        // Глобальный deny-набор заголовков окон (поверх всех профилей)
        GlobalTitleDenyRules: TArrayRecord<TGlobalTitleDenyRule>;
        // Сохранённые шаблоны deny-правил + имя последнего шаблона,
        // применённого в конструкторе (пусто = не выбран). Не связан жёстко
        // с GlobalTitleDenyRules: черновик настроек применяется отдельно
        DenyRuleSets: TArray<TDenyRuleSet>;
        ActiveDenyRuleSet: string;
        AISettings: TArrayRecord<TAIHub>;
        CurrentLanguage: string;
        ChmodPresets: TArray<TChmodPreset>;

        // Массивы для истории Chmod
        HistoryUsers: TArray<THistoryItem>;
        HistoryGroups: TArray<THistoryItem>;
        HistoryFiles: TArray<THistoryItem>;

        // Архивация
        ArchivePresets: TArray<TArchivePreset>;
        // Конструктор rsync: пользовательские предустановки
        RsyncPresets: TArray<TRsyncPreset>;
        // История путей архивации
        HistoryArchivePaths: TArray<THistoryItem>; // Для путей (Source)
        HistoryArchiveDests: TArray<THistoryItem>; // Для имен архивов (Dest)

        // Сохранение состояния контролов
        ArchiveLastFormat: Integer;
        ArchiveRelativePath: Boolean;
        ArchiveMaxCompression: Boolean;
        ArchiveSplit: Boolean;
        ArchiveSplitSize: Integer;

        // Глобальные горячие клавиши
        Hotkeys: THotkeySettings;
        CustomShortCuts: TArray<TCustomShortCut>;

        // Синхронизация Markdown
        SyncDirectory: string;
        SyncOnStart: Boolean;
        SyncOnExit: Boolean;

        // Периодический экспорт в Vault по таймеру: страховка от сбоя
        // или потери питания. True = раз в AutoExportIntervalMinutes
        // минут выполняется фоновая синхронизация Vault
        AutoExportEnabled: Boolean;
        // Минуты между экспортами (типовое значение 5)
        AutoExportIntervalMinutes: Integer;
        // Маркер инициализации: False = старый settings.json без этих полей
        AutoExportDefined: Boolean;

        // Фильтр по тегам: True = сниппет должен иметь все выбранные теги
        TagsMatchAll: Boolean;

        // Резервное копирование БД
        Backup: TBackupSettings;
        // Маркер инициализации: False = старый settings.json без узла Backup
        BackupDefined: Boolean;

        // Шифрование БД
        Db: TDbSecuritySettings;
        // Безопасность отдельных баз (профиль на каждый файл БД)
        DbProfiles: TArrayRecord<TDbSecurityProfile>;

        // Недавние базы данных: нормализованные пути файлов, самая
        // свежая первой, не более RECENT_DATABASES_LIMIT
        RecentDatabases: TArrayRecord<string>;

        // Окно выбора терминала: True = режим таблицы, False = плитки
        TerminalChooserTableView: Boolean;

        // Окно выбора терминала: True = группировать окна таблицы по процессу
        TerminalChooserGroupByProcess: Boolean;

        // Окно выбора терминала: True = панель предпросмотра развернута
        TerminalChooserPreviewVisible: Boolean;

        // Окно выбора терминала: сохраненная пользователем геометрия (0 = авто)
        TerminalChooserWidth: Integer;
        TerminalChooserHeight: Integer;
        TerminalChooserPreviewHeight: Integer;

        // Сканирование секретов при запуске/сохранении сниппетов:
        // True = строгий режим аудита (больше ложных срабатываний),
        // False = терпимый режим (по умолчанию)
        SecurityScanStrict: Boolean;

        // Периодическая фоновая проверка всех сниппетов сканером:
        // тост при появлении новых находок + подсветка проблемных строк
        SecurityBackgroundScanEnabled: Boolean;
        // Минуты между проверками (типовое значение 30)
        SecurityBackgroundScanIntervalMinutes: Integer;
        // Маркер инициализации: False = старый settings.json без этих полей
        SecurityBackgroundScanDefined: Boolean;

        // Лаунчер баз данных: когда показывать плитки выбора базы при старте
        // (LAUNCHER_SHOW_NEVER | ALWAYS | IF_MULTIPLE)
        DbLauncherShowMode: string;
        // Маркер инициализации: False = старый settings.json без этого поля
        DbLauncherDefined: Boolean;

        // LOCAL-макрос: таймаут, лимит вывода и режим захвата потока ошибок
        Local: TLocalSettings;
    end;

    // Интерфейс менеджера
    ISettingsManager = interface
        ['{A1B2C3D4-E5F6-47A8-9B0C-1D2E3F4A5B6C}']
        function GetSettings: TAppSettings;
        procedure SetSettings(const Value: TAppSettings);
        function GetCurrentLanguage: string;
        procedure SetCurrentLanguage(const Value: string);

        procedure Load;
        procedure Save;

        property Data: TAppSettings read GetSettings write SetSettings;
        property CurrentLanguage: string read GetCurrentLanguage write SetCurrentLanguage;
    end;

implementation

end.
