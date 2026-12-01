unit Common.Helpers;

interface

uses
    Core.Interfaces.Settings, Core.Interfaces.Passwords,
    MacroInputTypes,
    System.Classes,
    System.Generics.Collections,
    System.Generics.Defaults,
    System.Notification,
    Vcl.ComCtrls,
    Vcl.Controls,
    Vcl.Menus,
    Vcl.StdCtrls,
    System.SysUtils
    ;

type
    // Статический класс-помощник для работы с историей ввода (MRU)
    THistoryHelper = class
    public
        class procedure Add(var History: TArray<THistoryItem>; const NewValue: string;
            MaxItems: Integer = 15); overload;
        class procedure Add(var History: TArray<THistoryItem>; const NewValue, SourceId: string;
            MaxItems: Integer = 15); overload;
        class function FilterBySource(const History: TArray<THistoryItem>;
            const SourceId: string): TArray<THistoryItem>;
    end;

{ Показать тост-уведомление }
procedure ShowSimpleToast(const Text: string; const Title: string = ''; const AName: string = 'SnippetNotification');
{ Поддерживает ли система тост-уведомления }
function SimpleToastSupported: Boolean;
{ Снимает все показанные тосты и чистит кэш WinRT-уведомлений. Вызывать
  при закрытии приложения: классовый деструктор TNotificationCenterWinRT
  освобождает словарь тостов на финализации, когда Release-вызовы уже
  падают AV внутри WinRT-окружения }
procedure ShutdownToasts;
{ Подписка на клики по тост-уведомлениям (обработчик один на приложение) }
procedure SetToastNotificationHandler(Handler: TOnReceiveLocalNotification);
{ Поиск конкретного файла конфигурации или БД (Для TUIStateLoader и SQLite) }
function ResolvePath(const PathName: string; IsDirectory: Boolean = False): string;
{ Сокращение пути к БД для показа в подменю «Последние базы»: имя файла уже
  выводится первым, поэтому возвращается только каталоговая часть. Короткие
  пути (в пределах MaxLength) остаются как есть, длинные - диск + «\...» +
  два последних каталога. UNC и корень диска обрабатываются корректно }
function ShortenDbPath(const Path: string; MaxLength: Integer = 60): string;
{ Получение базовой папки для диалогов открытия/сохранения }
function GetDefaultDataDir: string;
{ Безопасное удаление содержимого TCustomEdit }
procedure WipeVCLControlText(Control: TCustomEdit);
{ Затирание блока памяти нулями }
procedure SecureZeroMemory(Ptr: Pointer; Size: NativeUInt);
{ Безопасное копирование в буфер обмена }
procedure CopyToClipboardSecure(const Text: string);
{ Безопасное уничтожение локальных строк в RAM }
procedure WipeString(var S: string);
{ Криптостойкое целое в диапазоне [0..Max-1]: RtlGenRandom + канонический Lemire }
function SecureRandom(Max: Integer): Integer;
{ Конвертация из Win32 (RegisterHotKey) в VCL (THotKey) }
procedure Win32HotkeyToVCL(const Config: THotkeyConfig; HotKeyCtrl: THotKey);
{ Конвертация из VCL (THotKey) в Win32 (RegisterHotKey) }
function VCLHotkeyToWin32(HotKeyCtrl: THotKey; Enabled: Boolean = True): THotkeyConfig;
function Win32ModifiersToShiftState(Modifiers: Cardinal): TShiftState;
{ Преобразование комбинации в красивую строку для интерфейса (например "Ctrl + Alt + Q") }
function HotkeyToString(const Config: THotkeyConfig): string;
{ Функция для генерации заголовка Basic Auth }
function GenerateHtpasswdString(const Username, Password: string): string;
{ Запуск git }
function RunCmdCommand(const WorkingDir, Command: string; out Output: string; TimeoutMs: Cardinal = 300000): Boolean;{ Логирование простых сообщений }
procedure LogMsg(const Msg: string);

{ Логирование исключений (class + message) + контекст }
procedure LogException(const Context: string; E: Exception);
function CaptureLocalStdout(const Command: string; PowerShell: Boolean;
    const IsCanceled: TFunc<Boolean>; out Output: string): Boolean; overload;
function CaptureLocalStdout(const Command: string; PowerShell: Boolean;
    const IsCanceled: TFunc<Boolean>; out Output: string;
    const Options: TLocalOptions): Boolean; overload;
function CaptureLocalStdout(const Command: string; PowerShell: Boolean;
    const IsCanceled: TFunc<Boolean>; out Output: string;
    const Options: TLocalOptions; out ExitCode: Integer;
    out ExitCodeSet: Boolean): Boolean; overload;
// Проверка и схлопывание JSON для LOCAL_MODE_JSON: на выходе одна строка
function CompactJsonOutput(const Text: string): string;

implementation

uses
    System.IOUtils,
    System.Hash,
    System.JSON,
    System.NetEncoding,
    System.SyncObjs,
    Common.Localization,
    Vcl.Clipbrd,
    Winapi.Windows
    ;

var
    GNotificationCenter: TNotificationCenter;
    GLogLock: TCriticalSection;
    GLogWriteCount: Integer;

procedure ShowSimpleToast(const Text: string; const Title: string = ''; const AName: string = 'SnippetNotification');
var
    Notification: TNotification;
begin
    if GNotificationCenter.Supported then
    begin
        Notification := GNotificationCenter.CreateNotification;
        try
            Notification.Name := AName;
            if (Title.IsEmpty) then
                Notification.Title := TUIStateLoader.GetMessage('Common.NotificationDefaultCaption')
            else
                Notification.Title := Title;
            Notification.AlertBody := Text;
            GNotificationCenter.PresentNotification(Notification);
        finally
            Notification.Free;
        end;
    end;
end;

function SimpleToastSupported: Boolean;
begin
    Result := GNotificationCenter.Supported;
end;

procedure SetToastNotificationHandler(Handler: TOnReceiveLocalNotification);
begin
    GNotificationCenter.OnReceiveLocalNotification := Handler;
end;

procedure ShutdownToasts;
begin
    // На системах без поддержки тостов кэш пуст по определению,
    // а CancelAll на несозданном нотифаере безопаснее не вызывать
    if not SimpleToastSupported then
        Exit;

    GNotificationCenter.CancelAll;
end;

function ResolvePath(const PathName: string; IsDirectory: Boolean = False): string;
var
    ExePath, DevPath, TargetDir: string;

    function NonEmptyDirOrFileExists(const APath: string): Boolean;
    begin
        if IsDirectory then
            // Папка существует И в ней есть файлы
            Result := DirectoryExists(APath) and (Length(TDirectory.GetFileSystemEntries(APath)) > 0)
        else
            Result := FileExists(APath);
    end;
begin
    ExePath := ExtractFilePath(ParamStr(0));

    // 1. Проверяем папку у пользователя (рядом с .exe)
    Result := TPath.Combine(ExePath, PathName);
    if NonEmptyDirOrFileExists(Result) then
        Exit;

    // 2. Ищем в папке разработчика (Assets\ExeData\...)
    DevPath := ExpandFileName(TPath.Combine(ExePath, '..\..\..\Assets\ExeData'));
    DevPath := TPath.Combine(DevPath, PathName);
    if NonEmptyDirOrFileExists(DevPath) then
    begin
        Result := DevPath;
        Exit;
    end;

    // 3. Если ничего не нашли, возвращаем путь рядом с .exe
    Result := TPath.Combine(ExePath, PathName);
    if IsDirectory then
        TargetDir := Result
    else
        TargetDir := ExtractFilePath(Result);

    if not TargetDir.IsEmpty and not DirectoryExists(TargetDir) then
        ForceDirectories(TargetDir);
end;

function GetDefaultDataDir: string;
var
    ExePath, DevPath: string;
begin
    ExePath := ExtractFilePath(ParamStr(0));

    // Формируем путь к папке разработчика
    DevPath := ExpandFileName(TPath.Combine(ExePath, '..\..\..\Assets\ExeData'));

    // Проверяем, существует ли такая ДИРЕКТОРИЯ (а не файл)
    if TDirectory.Exists(DevPath) then
        Result := DevPath
    else
        Result := ExePath; // Если папки нет, возвращаем директорию с .exe
end;

function ShortenDbPath(const Path: string; MaxLength: Integer): string;
var
    Dir, Drive, Rest: string;
    Parts: TArray<string>;
    TailStart, I: Integer;
begin
    // Отбрасываем имя файла: в меню оно уже выведено отдельным словом
    Dir := ExtractFileDir(ExcludeTrailingPathDelimiter(Path));
    if Dir.IsEmpty or (Length(Dir) <= MaxLength) then
        Exit(Dir);

    // Относительные пути сокращать нечего
    Drive := ExtractFileDrive(Dir);
    if Drive.IsEmpty then
        Exit(Dir);

    Rest := Dir.Substring(Length(Drive));
    // ExcludeEmpty: UNC '\\server\share' уходит в Drive целиком,
    // здесь остаются только каталоги
    Parts := Rest.Split(['\'], TStringSplitOptions.ExcludeEmpty);
    if Length(Parts) = 0 then
        Exit(Dir);

    TailStart := High(Parts) - 1;
    if TailStart < Low(Parts) then
        TailStart := Low(Parts);

    Result := Drive + '\...';
    for I := TailStart to High(Parts) do
        Result := Result + '\' + Parts[I];

    // Сокращение не выигрывает в длине (например, один глубокий каталог
    // длиннее порога) - экономии нет, возвращаем путь как есть
    if Length(Result) >= Length(Dir) then
        Result := Dir;
end;

procedure WipeVCLControlText(Control: TCustomEdit);
var
    S: string;
begin
    if not Assigned(Control) or (Control.GetTextLen = 0) then Exit;
    // Физически перезаписываем участок памяти контрола нулями,
    // прежде чем освободить строку
    S := Control.Text;
    if StringRefCount(S) = 1 then
        SecureZeroMemory(PChar(S), Length(S) * SizeOf(Char));
    Control.Text := '';
end;

procedure SecureZeroMemory(Ptr: Pointer; Size: NativeUInt);
begin
    // Не стоит ли затирать рандомными данными?
    if (Ptr <> nil) and (Size > 0) then
        FillChar(Ptr^, Size, 0);
end;

procedure CopyToClipboardSecure(const Text: string);
var
    ExcludeFormat: UINT;
    MemBlock: HGLOBAL;
begin
    // 1. Регистрируем спец. формат Windows 10/11 для пропуска истории буфера обмена (Win+V)
    // Любой нормальный менеджер буфера обмена (и сама ОС) проигнорирует этот текст
    ExcludeFormat := RegisterClipboardFormat('ExcludeClipboardContentFromMonitor');

    Vcl.Clipbrd.Clipboard.Open;
    try
        Vcl.Clipbrd.Clipboard.AsText := Text;

        // Говорим системе не вести лог этого копирования
        if ExcludeFormat <> 0 then
        begin
            MemBlock := GlobalAlloc(GMEM_MOVEABLE or GMEM_ZEROINIT, 1);
            if MemBlock <> 0 then
                SetClipboardData(ExcludeFormat, MemBlock);
        end;
    finally
        Vcl.Clipbrd.Clipboard.Close;
    end;
end;

procedure WipeString(var S: string);
begin
    // StringRefCount возвращает -1 для строковых констант (литералов в коде).
    // Попытка затереть константу вызовет краш (Access Violation).
    if (S <> '') and (StringRefCount(S) = 1) then
    begin
        // Физически затираем оригинальный блок памяти нулями
        SecureZeroMemory(PChar(S), Length(S) * SizeOf(Char));
    end;
    S := ''; // Обнуляем указатель
end;

// Криптографический ГСЧ ОС (advapi32, SystemFunction036)
function RtlGenRandom(RandomBuffer: Pointer; RandomBufferLength: ULONG): BOOLEAN; stdcall;
    external 'advapi32.dll' name 'SystemFunction036';

function SecureRandom(Max: Integer): Integer;
var
    Buffer: Cardinal;
    UMax: Cardinal;
    AcceptThreshold: Cardinal;
    Guid: TGUID;
    HashBytes: TBytes;
    Product: UInt64;
begin
    if Max <= 0 then Exit(0);
    UMax := Cardinal(Max);
    // Канонический Lemire: порог отбраковки = 2^32 mod UMax. Отбраковка
    // по младшим словам < UMax даёт небольшое смещение распределения
    AcceptThreshold := Cardinal(UInt64($100000000) mod UInt64(UMax));
    repeat
        if not RtlGenRandom(@Buffer, SizeOf(Buffer)) then
        begin
            // Аварийный источник, если системный ГСЧ недоступен
            CreateGUID(Guid);
            HashBytes := THashSHA2.GetHashBytes(Guid.ToString);
            Move(HashBytes[0], Buffer, SizeOf(Buffer));
        end;
        Product := UInt64(Buffer) * UInt64(UMax);
    until Cardinal(Product) >= AcceptThreshold;
    Result := Integer(Product shr 32);
end;

procedure LogMsg(const Msg: string);
const
    // Ротация: размер файла проверяем не на каждой записи, а раз в N записей
    LOG_ROTATION_CHECK_INTERVAL = 256;
    // Порог ротации: 1 МБ
    LOG_ROTATION_SIZE_LIMIT = 1 * 1024 * 1024;
var
    LogPath, OldPath: string;
begin
    if not Assigned(GLogLock) then
        Exit;
    try
        GLogLock.Enter;
        try
            LogPath := ResolvePath('SSHSnippetsKeeper.log');
            // Раз в LOG_ROTATION_CHECK_INTERVAL записей проверяем размер и
            // при превышении порога переименовываем .log в .log.old
            // (старый .log.old перезаписывается)
            Inc(GLogWriteCount);
            if GLogWriteCount >= LOG_ROTATION_CHECK_INTERVAL then
            begin
                GLogWriteCount := 0;
                try
                    if TFile.Exists(LogPath) and
                        (TFile.GetSize(LogPath) > LOG_ROTATION_SIZE_LIMIT) then
                    begin
                        OldPath := ChangeFileExt(LogPath, '.log.old');
                        if TFile.Exists(OldPath) then
                            TFile.Delete(OldPath);
                        TFile.Move(LogPath, OldPath);
                    end;
                except
                    // Не удалось проверить размер или повернуть - пишем дальше
                end;
            end;
            TFile.AppendAllText(
                LogPath,
                FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) + ' [TID ' +
                IntToStr(GetCurrentThreadId) + '] ' + Msg + sLineBreak,
                TEncoding.UTF8);
        finally
            GLogLock.Leave;
        end;
    except
        // Никогда не выбрасываем исключения
    end;
end;

procedure LogException(const Context: string; E: Exception);
begin
    if E = nil then
        Exit;
    LogMsg('EXCEPTION in ' + Context + ': ' + E.ClassName + ': ' + E.Message);
end;

{ THistoryHelper }

class function THistoryHelper.FilterBySource(const History: TArray<THistoryItem>;
    const SourceId: string): TArray<THistoryItem>;
var
    Item: THistoryItem;
    Count: Integer;
begin
    SetLength(Result, Length(History));
    Count := 0;
    for Item in History do
        if Item.SourceId = SourceId then
        begin
            Result[Count] := Item;
            Inc(Count);
        end;
    SetLength(Result, Count);
end;

class procedure THistoryHelper.Add(var History: TArray<THistoryItem>;
    const NewValue: string; MaxItems: Integer);
begin
    Add(History, NewValue, '', MaxItems);
end;

class procedure THistoryHelper.Add(var History: TArray<THistoryItem>;
    const NewValue, SourceId: string; MaxItems: Integer);
var
    I, OtherCount: Integer;
    SourceHistory, UpdatedHistory: TArray<THistoryItem>;
    Item: THistoryItem;
begin
    if NewValue.Trim = '' then
        Exit;

    SourceHistory := FilterBySource(History, SourceId);
    I := 0;
    while (I < Length(SourceHistory)) and not SameText(SourceHistory[I].Value, NewValue) do
        Inc(I);

    if I = Length(SourceHistory) then
    begin
        SetLength(SourceHistory, I + 1);
        SourceHistory[I].Value := NewValue;
        SourceHistory[I].SourceId := SourceId;
    end;
    Inc(SourceHistory[I].UseCount);

    TArray.Sort<THistoryItem>(SourceHistory, TComparer<THistoryItem>.Construct(
        function(const Left, Right: THistoryItem): Integer
        begin
            Result := Right.UseCount - Left.UseCount;
        end));
    if Length(SourceHistory) > MaxItems then
        SetLength(SourceHistory, MaxItems);

    SetLength(UpdatedHistory, Length(History));
    OtherCount := 0;
    for Item in History do
        if Item.SourceId <> SourceId then
        begin
            UpdatedHistory[OtherCount] := Item;
            Inc(OtherCount);
        end;
    SetLength(UpdatedHistory, OtherCount + Length(SourceHistory));
    for I := 0 to High(SourceHistory) do
        UpdatedHistory[OtherCount + I] := SourceHistory[I];
    History := UpdatedHistory;
end;

function Win32ModifiersToShiftState(Modifiers: Cardinal): TShiftState;
begin
    Result := [];
    if (Modifiers and MOD_ALT) <> 0 then
        Include(Result, ssAlt);
    if (Modifiers and MOD_CONTROL) <> 0 then
        Include(Result, ssCtrl);
    if (Modifiers and MOD_SHIFT) <> 0 then
        Include(Result, ssShift);
end;

procedure Win32HotkeyToVCL(const Config: THotkeyConfig; HotKeyCtrl: THotKey);
begin
    // Vcl.Menus.ShortCut сам соберет правильный Integer (TShortCut),
    // а компонент THotKey автоматически обновит свои визуальные Modifiers
    HotKeyCtrl.HotKey := Vcl.Menus.ShortCut(Config.Key, Win32ModifiersToShiftState(Config.Modifiers));
end;

function VCLHotkeyToWin32(HotKeyCtrl: THotKey; Enabled: Boolean = True): THotkeyConfig;
var
    Key: Word;
    ShiftState: TShiftState;
    WinModifiers: Cardinal;
begin
    // Расщепляем TShortCut обратно на кнопку и стандартный TShiftState
    Vcl.Menus.ShortCutToKey(HotKeyCtrl.HotKey, Key, ShiftState);

    WinModifiers := 0;
    // Собираем флаги Win32
    if ssAlt in ShiftState then
        WinModifiers := WinModifiers or MOD_ALT;
    if ssCtrl in ShiftState then
        WinModifiers := WinModifiers or MOD_CONTROL;
    if ssShift in ShiftState then
        WinModifiers := WinModifiers or MOD_SHIFT;

    Result.Modifiers := WinModifiers;
    Result.Key := Key;
    Result.Enabled := Enabled and (Result.Key <> 0);
end;

function HotkeyToString(const Config: THotkeyConfig): string;
var
    Parts: string;
    KeyName: array[0..31] of Char;
    ScanCode: UINT;
begin
    if not Config.Enabled or (Config.Key = 0) then
        Exit('');

    Parts := '';
    if (Config.Modifiers and MOD_CONTROL) <> 0 then Parts := Parts + 'Ctrl + ';
    if (Config.Modifiers and MOD_ALT) <> 0 then Parts := Parts + 'Alt + ';
    if (Config.Modifiers and MOD_SHIFT) <> 0 then Parts := Parts + 'Shift + ';
    if (Config.Modifiers and MOD_WIN) <> 0 then Parts := Parts + 'Win + ';

    ScanCode := MapVirtualKey(Config.Key, MAPVK_VK_TO_VSC);
    if GetKeyNameText(ScanCode shl 16, KeyName, Length(KeyName)) > 0 then
        Parts := Parts + string(KeyName)
    else
        Parts := Parts + Chr(Config.Key);

    Result := Parts;
end;

function GenerateHtpasswdString(const Username, Password: string): string;
var
    HashBytes: TBytes;
    Base64Str: string;
begin
    // 1. Получаем SHA-1 хэш от пароля в виде "сырых" байтов (не HEX-строку!)
    HashBytes := THashSHA1.GetHashBytes(Password);

    // 2. Кодируем эти байты в стандартный Base64
    Base64Str := TNetEncoding.Base64.EncodeBytesToString(HashBytes);

    // 3. На всякий случай удаляем возможные переносы строк (Base64 иногда их вставляет)
    Base64Str := Base64Str.Replace(#13#10, '', [rfReplaceAll]);

    // 4. Возвращаем готовую строку для вставки в файл .htpasswd
    Result := Format('%s:{SHA}%s', [Username, Base64Str]);
end;

const
    // В Winapi.Windows отсутствуют
    PROC_THREAD_ATTRIBUTE_HANDLE_LIST = $20002;
    CREATE_EXTENDED_STARTUPINFO_PRESENT = $00080000;

type
    // Расширенный STARTUPINFO с указателем на список атрибутов потока
    TStartupInfoExW = record
        StartupInfo: TStartupInfoW;
        lpAttributeList: Pointer;
    end;

// Обход обертки Winapi.Windows: ее var-параметр lpReturnSize не дает
// передать NULL, а вызов с ненулевым lpReturnSize на текущих сборках
// Windows возвращает ERROR_INVALID_PARAMETER
function UpdateProcThreadAttributeRaw(lpAttributeList: Pointer; dwFlags: DWORD; Attribute: UInt64;
    lpValue: Pointer; cbSize: NativeUInt; lpPreviousValue: Pointer; lpReturnSize: Pointer): BOOL; stdcall;
    external kernel32 name 'UpdateProcThreadAttribute';

function RunCmdCommand(const WorkingDir, Command: string; out Output: string; TimeoutMs: Cardinal): Boolean;
var
    SecurityAttr: TSecurityAttributes;
    ReadPipe, WritePipe: THandle;
    StartInfoEx: TStartupInfoExW;
    ProcInfo: TProcessInformation;
    AttrList: PProcThreadAttributeList;
    AttrListSize: NativeUInt;
    InheritList: array[0..0] of THandle;
    Buffer: array[0..2047] of AnsiChar;
    BytesRead, BytesAvail: DWORD;
    FullCommand, CmdPath: string;
    WorkDirPtr: PChar;
    StartTime: DWORD;
    WaitResult: DWORD;
    SB: TStringBuilder;
begin
    Result := False;
    Output := '';
    SB := TStringBuilder.Create;
    ReadPipe := 0;
    WritePipe := 0;
    try
        FillChar(SecurityAttr, SizeOf(SecurityAttr), 0);
        SecurityAttr.nLength := SizeOf(SecurityAttr);
        SecurityAttr.bInheritHandle := True;

        // 1. Создаем Pipe
        if not CreatePipe(ReadPipe, WritePipe, @SecurityAttr, 0) then
            Exit;

        // Абсолютный путь к системному cmd.exe: CreateProcess не должен
        // искать исполняемый файл по CWD и PATH
        CmdPath := GetEnvironmentVariable('SystemRoot');
        if CmdPath = '' then
            CmdPath := 'C:\Windows';
        CmdPath := CmdPath + '\System32\cmd.exe';

        FillChar(StartInfoEx, SizeOf(StartInfoEx), 0);
        StartInfoEx.StartupInfo.cb := SizeOf(StartInfoEx);
        StartInfoEx.StartupInfo.dwFlags := STARTF_USESHOWWINDOW or STARTF_USESTDHANDLES;
        StartInfoEx.StartupInfo.wShowWindow := SW_HIDE; // Скрываем окно
        StartInfoEx.StartupInfo.hStdOutput := WritePipe;
        StartInfoEx.StartupInfo.hStdError := WritePipe; // Перенаправляем ошибки в тот же поток

        // Ребенку наследуется только пайп вывода: остальные наследуемые
        // хендлы процесса (пайпы движка Python, сокеты) дочернему процессу
        // больше не достаются
        AttrList := nil;
        AttrListSize := 0;
        InitializeProcThreadAttributeList(nil, 1, 0, AttrListSize);
        GetMem(AttrList, AttrListSize);
        try
            if not InitializeProcThreadAttributeList(AttrList, 1, 0, AttrListSize) then
                Exit;

            InheritList[0] := WritePipe;
            if not UpdateProcThreadAttributeRaw(AttrList, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST,
                @InheritList, SizeOf(InheritList), nil, nil) then
                Exit;

            // Список атрибутов передается внутри расширенного StartupInfo
            StartInfoEx.lpAttributeList := AttrList;

            // /s /c с внешними кавычками вокруг Command: cmd не вырезает
            // внутренние кавычки команды, спецсимволы пути (& и т.п.)
            // остаются литералами. Контракт: Command закавыччен вызывающей стороной
            FullCommand := '"' + CmdPath + '" /s /c "' + Command + '"';

            // Устанавливаем рабочую директорию
            if WorkingDir <> '' then
                WorkDirPtr := PChar(WorkingDir)
            else
                WorkDirPtr := nil;

            // 2. Запускаем процесс
            if CreateProcess(PChar(CmdPath), PChar(FullCommand), nil, nil, True,
                CREATE_NO_WINDOW or CREATE_EXTENDED_STARTUPINFO_PRESENT, nil, WorkDirPtr,
                StartInfoEx.StartupInfo, ProcInfo) then
            begin
                // Обязательно закрываем WritePipe со стороны родителя, иначе ReadFile может заблокироваться
                CloseHandle(WritePipe);
                WritePipe := 0;

                StartTime := GetTickCount;
                Result := True;

                // 3. Главный цикл: чтение + проверка таймаута + проверка состояния процесса
                while True do
                begin
                    // Проверка таймаута (Cardinal-арифметика защищает от переполнения GetTickCount)
                    if (TimeoutMs <> INFINITE) and (Cardinal(GetTickCount - StartTime) > TimeoutMs) then
                    begin
                        TerminateProcess(ProcInfo.hProcess, UINT(1));
                        WaitForSingleObject(ProcInfo.hProcess, 1000); // Даем время на завершение
                        Result := False;
                        Break;
                    end;

                    // Проверяем наличие данных в пайпе без блокировки потока
                    BytesAvail := 0;
                    if PeekNamedPipe(ReadPipe, nil, 0, nil, @BytesAvail, nil) and (BytesAvail > 0) then
                    begin
                        // Читаем доступные данные
                        if ReadFile(ReadPipe, Buffer, SizeOf(Buffer) - 1, BytesRead, nil) and (BytesRead > 0) then
                        begin
                            Buffer[BytesRead] := #0;
                            // Конвертируем вывод CMD (обычно CP866) в системную ANSI
                            OemToCharA(Buffer, Buffer);
                            SB.Append(string(AnsiString(Buffer)));
                        end;
                    end
                    else
                    begin
                        // Если данных пока нет, проверяем, жив ли процесс (ждем 50 мс, чтобы не грузить CPU)
                        WaitResult := WaitForSingleObject(ProcInfo.hProcess, 50);

                        if WaitResult = WAIT_OBJECT_0 then
                        begin
                            // Процесс завершился, дочитываем остатки из пайпа, если они есть
                            while PeekNamedPipe(ReadPipe, nil, 0, nil, @BytesAvail, nil) and (BytesAvail > 0) do
                            begin
                                if ReadFile(ReadPipe, Buffer, SizeOf(Buffer) - 1, BytesRead, nil) and (BytesRead > 0) then
                                begin
                                    Buffer[BytesRead] := #0;
                                    OemToCharA(Buffer, Buffer);
                                    SB.Append(string(AnsiString(Buffer)));
                                end
                                else
                                    Break;
                            end;

                            Break; // Выходим из главного цикла
                        end;
                    end;
                end;

                CloseHandle(ProcInfo.hProcess);
                CloseHandle(ProcInfo.hThread);
            end;
            // WritePipe для неуспешного CreateProcess закрывает finally ниже
        finally
            if AttrList <> nil then
            begin
                DeleteProcThreadAttributeList(AttrList);
                FreeMem(AttrList);
            end;
            // ReadPipe и WritePipe закрываем по одному разу в единственной
            // точке: ранние выходы (не поднялся атрибут-лист/процесс) раньше
            // оставляли хендлы открытыми до конца жизни процесса
            if WritePipe <> 0 then
                CloseHandle(WritePipe);
            if ReadPipe <> 0 then
                CloseHandle(ReadPipe);
        end;
        Output := SB.ToString;
    finally
        SB.Free;
    end;
end;

function CompactJsonOutput(const Text: string): string;
var
    Value: TJSONValue;
begin
    Value := TJSONObject.ParseJSONValue(Text);
    if Value = nil then
        raise Exception.Create('LOCAL: output is not valid JSON.');
    try
        Result := Value.ToJSON;
    finally
        Value.Free;
    end;
end;

function CaptureLocalStdout(const Command: string; PowerShell: Boolean;
    const IsCanceled: TFunc<Boolean>; out Output: string): Boolean;
var
    IgnoredCode: Integer;
    IgnoredSet: Boolean;
begin
    Result := CaptureLocalStdout(Command, PowerShell, IsCanceled, Output,
        MakeDefaultLocalOptions, IgnoredCode, IgnoredSet);
end;

function CaptureLocalStdout(const Command: string; PowerShell: Boolean;
    const IsCanceled: TFunc<Boolean>; out Output: string;
    const Options: TLocalOptions): Boolean;
var
    IgnoredCode: Integer;
    IgnoredSet: Boolean;
begin
    Result := CaptureLocalStdout(Command, PowerShell, IsCanceled, Output,
        Options, IgnoredCode, IgnoredSet);
end;

function CaptureLocalStdout(const Command: string; PowerShell: Boolean;
    const IsCanceled: TFunc<Boolean>; out Output: string;
    const Options: TLocalOptions; out ExitCode: Integer;
    out ExitCodeSet: Boolean): Boolean;
var
    TimeoutMs, MaxOutputBytes: Integer;
    CaptureStderr, JsonMode: Boolean;
    Security: TSecurityAttributes;
    Info: TStartupInfoExW;
    Process: TProcessInformation;
    JobLimits: TJobObjectExtendedLimitInformation;
    Job, ReadPipe, WritePipe, NullDevice: THandle;
    Handles: array[0..1] of THandle;
    AttrSize: NativeUInt;
    AttrReady, InJob: Boolean;
    Dir: array[0..MAX_PATH] of Char;
    Len, Available, BytesRead, RawExitCode, CodePage, WaitResult: DWORD;
    Deadline: UInt64;
    Exe, Args, FullCommand: string;
    Bytes: TBytes;
    Size, Offset, CharCount: Integer;
    ErrorCode: DWORD;
begin
    Output := '';
    Result := False;
    ExitCode := 0;
    ExitCodeSet := False;
    TimeoutMs := Options.TimeoutMs;
    if (TimeoutMs < MIN_LOCAL_TIMEOUT_MS) or (TimeoutMs > MAX_LOCAL_TIMEOUT_MS) then
        TimeoutMs := DEFAULT_LOCAL_TIMEOUT_MS;
    MaxOutputBytes := Options.MaxOutputBytes;
    if (MaxOutputBytes < MIN_LOCAL_OUTPUT_BYTES) or
        (MaxOutputBytes > MAX_LOCAL_OUTPUT_BYTES) then
        MaxOutputBytes := DEFAULT_LOCAL_MAX_OUTPUT_BYTES;
    CaptureStderr := Options.Mode = LOCAL_MODE_STDERR;
    JsonMode := Options.Mode = LOCAL_MODE_JSON;
    Job := 0;
    ReadPipe := 0;
    WritePipe := 0;
    NullDevice := INVALID_HANDLE_VALUE;
    Process := Default(TProcessInformation);
    Info := Default(TStartupInfoExW);
    AttrReady := False;
    InJob := False;
    try
        Len := GetSystemDirectoryW(@Dir[0], Length(Dir));
        if (Len = 0) or (Len >= Length(Dir)) then
            RaiseLastOSError;
        SetString(Exe, PChar(@Dir[0]), Len);
        if PowerShell then
        begin
            Exe := Exe + '\WindowsPowerShell\v1.0\powershell.exe';
            Args := ' -NoLogo -NoProfile -NonInteractive -EncodedCommand ' +
                TNetEncoding.Base64.EncodeBytesToString(TEncoding.Unicode.GetBytes(
                    '$ErrorActionPreference = ''Stop''; [Console]::OutputEncoding = ' +
                    '[System.Text.UTF8Encoding]::new($false); ' + Command + sLineBreak +
                    'if ($null -ne $LASTEXITCODE) { exit $LASTEXITCODE }')).Replace(#13, '').Replace(#10, '');
            CodePage := CP_UTF8;
        end
        else
        begin
            Exe := Exe + '\cmd.exe';
            Args := ' /d /s /c "' + Command + '"';
            CodePage := GetOEMCP;
        end;
        FullCommand := '"' + Exe + '"' + Args;
        UniqueString(FullCommand);

        Job := CreateJobObject(nil, nil);
        if Job = 0 then
            RaiseLastOSError;
        JobLimits := Default(TJobObjectExtendedLimitInformation);
        JobLimits.BasicLimitInformation.LimitFlags := JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
        Win32Check(SetInformationJobObject(Job, JobObjectExtendedLimitInformation,
            @JobLimits, SizeOf(JobLimits)));

        Security := Default(TSecurityAttributes);
        Security.nLength := SizeOf(Security);
        Security.bInheritHandle := True;
        Win32Check(CreatePipe(ReadPipe, WritePipe, @Security, 0));
        NullDevice := CreateFile('NUL', GENERIC_READ or GENERIC_WRITE,
            FILE_SHARE_READ or FILE_SHARE_WRITE, @Security, OPEN_EXISTING, 0, 0);
        if NullDevice = INVALID_HANDLE_VALUE then
            RaiseLastOSError;

        AttrSize := 0;
        InitializeProcThreadAttributeList(nil, 1, 0, AttrSize);
        if AttrSize = 0 then
            RaiseLastOSError;
        GetMem(Info.lpAttributeList, AttrSize);
        Win32Check(InitializeProcThreadAttributeList(Info.lpAttributeList, 1, 0, AttrSize));
        AttrReady := True;
        Handles[0] := WritePipe;
        Handles[1] := NullDevice;
        Win32Check(UpdateProcThreadAttributeRaw(Info.lpAttributeList, 0,
            PROC_THREAD_ATTRIBUTE_HANDLE_LIST, @Handles, SizeOf(Handles), nil, nil));
        Info.StartupInfo.cb := SizeOf(Info);
        Info.StartupInfo.dwFlags := STARTF_USESTDHANDLES;
        Info.StartupInfo.hStdInput := NullDevice;
        if CaptureStderr then
            Info.StartupInfo.hStdError := WritePipe
        else
            Info.StartupInfo.hStdError := NullDevice;
        Info.StartupInfo.hStdOutput := WritePipe;
        if IsCanceled() then
            Exit;
        Win32Check(CreateProcess(PChar(Exe), PChar(FullCommand), nil, nil, True,
            CREATE_SUSPENDED or CREATE_NO_WINDOW or CREATE_EXTENDED_STARTUPINFO_PRESENT,
            nil, nil, Info.StartupInfo, Process));
        Win32Check(AssignProcessToJobObject(Job, Process.hProcess));
        InJob := True;
        if IsCanceled() then
            Exit;
        if ResumeThread(Process.hThread) = DWORD(-1) then
            RaiseLastOSError;
        CloseHandle(WritePipe);
        WritePipe := 0;

        Deadline := GetTickCount64 + TimeoutMs;
        SetLength(Bytes, MaxOutputBytes);
        Size := 0;
        while True do
        begin
            if IsCanceled() then
                Exit;
            if GetTickCount64 >= Deadline then
                raise Exception.CreateFmt('LOCAL: execution timed out (%d ms).',
                    [TimeoutMs]);
            Available := 0;
            if not PeekNamedPipe(ReadPipe, nil, 0, nil, @Available, nil) then
            begin
                ErrorCode := GetLastError;
                if ErrorCode <> ERROR_BROKEN_PIPE then
                    RaiseLastOSError(ErrorCode);
            end;
            if Available > 0 then
            begin
                if Available > DWORD(MaxOutputBytes - Size) then
                    raise Exception.CreateFmt('LOCAL: output exceeded %d bytes.',
                        [MaxOutputBytes]);
                Win32Check(ReadFile(ReadPipe, Bytes[Size], Available, BytesRead, nil));
                Inc(Size, BytesRead);
                Continue;
            end;
            WaitResult := WaitForSingleObject(Process.hProcess, 25);
            if WaitResult = WAIT_OBJECT_0 then
            begin
                Available := 0;
                if PeekNamedPipe(ReadPipe, nil, 0, nil, @Available, nil) then
                begin
                    if Available > 0 then
                        Continue;
                end
                else
                begin
                    ErrorCode := GetLastError;
                    if ErrorCode <> ERROR_BROKEN_PIPE then
                        RaiseLastOSError(ErrorCode);
                end;
                Break;
            end;
            if WaitResult <> WAIT_TIMEOUT then
                RaiseLastOSError;
        end;
        Win32Check(GetExitCodeProcess(Process.hProcess, RawExitCode));
        if RawExitCode > $7FFFFFFF then
            ExitCode := Integer(RawExitCode - $100000000)
        else
            ExitCode := Integer(RawExitCode);
        ExitCodeSet := True;
        if ExitCode <> 0 then
            raise Exception.CreateFmt('LOCAL: process exited with code %s.', [UIntToStr(RawExitCode)]);

        Offset := 0;
        if (CodePage = CP_UTF8) and (Size >= 3) and
           (Bytes[0] = $EF) and (Bytes[1] = $BB) and (Bytes[2] = $BF) then
            Offset := 3;
        if Size > Offset then
        begin
            CharCount := MultiByteToWideChar(CodePage, MB_ERR_INVALID_CHARS,
                PAnsiChar(@Bytes[Offset]), Size - Offset, nil, 0);
            if CharCount = 0 then
                RaiseLastOSError;
            SetLength(Output, CharCount);
            if MultiByteToWideChar(CodePage, MB_ERR_INVALID_CHARS,
                PAnsiChar(@Bytes[Offset]), Size - Offset, PChar(Output), CharCount) = 0 then
                RaiseLastOSError;
        end;
        if JsonMode then
            Output := CompactJsonOutput(Output);
        Result := not IsCanceled();
    finally
        if (Process.hProcess <> 0) and not InJob then
            TerminateProcess(Process.hProcess, 1);
        if Job <> 0 then
            CloseHandle(Job);
        if Process.hThread <> 0 then
            CloseHandle(Process.hThread);
        if Process.hProcess <> 0 then
            CloseHandle(Process.hProcess);
        if AttrReady then
            DeleteProcThreadAttributeList(Info.lpAttributeList);
        FreeMem(Info.lpAttributeList);
        if NullDevice <> INVALID_HANDLE_VALUE then
            CloseHandle(NullDevice);
        if WritePipe <> 0 then
            CloseHandle(WritePipe);
        if ReadPipe <> 0 then
            CloseHandle(ReadPipe);
    end;
end;

initialization
    GNotificationCenter := TNotificationCenter.Create(nil);
    GLogLock := TCriticalSection.Create;


finalization
    FreeAndNil(GNotificationCenter);
    FreeAndNil(GLogLock);

end.

