unit Common.CmdLine;

interface

type
    TCmdLineParams = record
        DbPath: string;
        UserName: string;
        NoSync: Boolean;
        Minimized: Boolean;
        Migrate: Boolean;
        // Снапшот БД; BackupPath - необязательный аргумент (папка или файл)
        Backup: Boolean;
        BackupPath: string;
        // Проверка целостности (integrity_check + foreign_key_check)
        CheckDB: Boolean;
        // Путь для создания новой БД с базовой схемой
        NewDB: string;
        // /newdb без демо-набора: только схема, без пространств и сниппетов
        NoDemoData: Boolean;
        Version: Boolean;
        Help: Boolean;
        // Диагностика установки: `doctor` или -doctor, -json - компактный вывод
        Doctor: Boolean;
        Json: Boolean;
        // Неинтерактивные команды над библиотекой сниппетов
        SearchQuery: string;
        List: Boolean;
        Hosts: Boolean;
        ExportPath: string;
        ExportAudit: Boolean;
        AuditExportPath: string;
        AuditFrom, AuditTo: Int64;
        AuditHost, AuditStatus: string;
        InvalidAuditFilter: Boolean;
        UseFTS: Boolean;
        Limit: Integer; // 0 = без явного ограничения
        // Безопасный предпросмотр макроса: -run=<id> -dry-run.
        // 0 = ключа нет, -1 = некорректное значение
        RunSnippetID: Integer;
        DryRun: Boolean;
        // Проверка deny-политики из файла: -check-deny=<file> -title=<текст>.
        // БД не нужна: политика читается целиком из JSON
        CheckDenyFile: string;
        CheckDenyTitle: string;

        class function Parse: TCmdLineParams; static;
        class function ParseFrom(const Args: TArray<string>): TCmdLineParams; static;

        // Есть ли ключ, обрабатываемый консольным режимом до запуска GUI
        function HasConsoleCommand: Boolean;
    end;

implementation

uses
    System.SysUtils
    ;

class function TCmdLineParams.Parse: TCmdLineParams;
var
    Args: TArray<string>;
    I: Integer;
begin
    SetLength(Args, ParamCount);
    for I := 1 to ParamCount do
        Args[I - 1] := ParamStr(I);
    Result := ParseFrom(Args);
end;

class function TCmdLineParams.ParseFrom(const Args: TArray<string>): TCmdLineParams;

    function NormalizeSwitch(const AToken: string): string;
    begin
        Result := AToken.TrimLeft(['-', '/']).ToLower;
    end;

    function IsSwitchToken(const AToken: string): Boolean;
    begin
        Result := (AToken <> '') and CharInSet(AToken[1], ['-', '/']);
    end;

var
    I: Integer;
    S, Name, Value: string;
    EqPos: Integer;
begin
    Result := Default(TCmdLineParams);

    I := 0;
    while I < Length(Args) do
    begin
        S := Args[I].Trim;

        // `doctor` - единственная команда без ключа: её пишут просто словом
        if SameText(S, 'doctor') then
        begin
            Result.Doctor := True;
            Inc(I);
            Continue;
        end;

        if IsSwitchToken(S) then
        begin
            Value := '';
            EqPos := Pos('=', S);

            if EqPos > 0 then
            begin
                Name := NormalizeSwitch(Copy(S, 1, EqPos - 1));
                Value := Copy(S, EqPos + 1, MaxInt).Trim;
            end
            else
            begin
                Name := NormalizeSwitch(S);

                // db, user, newdb, backup - потребляют следующий токен,
                // если он не является ключом (для backup значение опционально)
                if (Name = 'db') or (Name = 'user') or (Name = 'newdb') or
                    (Name = 'backup') or (Name = 'search') or (Name = 'export') or
                    (Name = 'limit') or (Name = 'run') or
                    (Name = 'check-deny') or (Name = 'checkdeny') or
                    (Name = 'title') or (Name = 'export-audit') or
                    (Name = 'from') or (Name = 'to') or (Name = 'host') or
                    (Name = 'status') then
                    if (I + 1 < Length(Args)) and (not IsSwitchToken(Args[I + 1].Trim)) then
                    begin
                        Inc(I);
                        Value := Args[I].Trim;
                    end;
            end;

            if Name = 'db' then
                Result.DbPath := Value
            else if Name = 'user' then
                Result.UserName := Value
            else if (Name = 'nosync') or (Name = 'no-sync') then
                Result.NoSync := True
            else if (Name = 'minimized') or (Name = 'min') then
                Result.Minimized := True
            else if Name = 'migrate' then
                Result.Migrate := True
            else if Name = 'backup' then
            begin
                Result.Backup := True;
                Result.BackupPath := Value;
            end
            else if Name = 'checkdb' then
                Result.CheckDB := True
            else if Name = 'newdb' then
                Result.NewDB := Value
            else if (Name = 'nodemo') or (Name = 'no-demo') then
                Result.NoDemoData := True
            else if Name = 'version' then
                Result.Version := True
            else if (Name = 'help') or (Name = 'h') or (Name = '?') then
                Result.Help := True
            else if Name = 'doctor' then
                Result.Doctor := True
            else if Name = 'json' then
                Result.Json := True
            else if Name = 'search' then
                Result.SearchQuery := Value
            else if Name = 'list' then
                Result.List := True
            else if Name = 'hosts' then
                Result.Hosts := True
            else if Name = 'export' then
                Result.ExportPath := Value
            else if Name = 'export-audit' then
            begin
                Result.ExportAudit := True;
                Result.AuditExportPath := Value;
            end
            else if Name = 'from' then
            begin
                if not TryStrToInt64(Value, Result.AuditFrom) or (Result.AuditFrom <= 0) then
                    Result.InvalidAuditFilter := True;
            end
            else if Name = 'to' then
            begin
                if not TryStrToInt64(Value, Result.AuditTo) or (Result.AuditTo <= 0) then
                    Result.InvalidAuditFilter := True;
            end
            else if Name = 'host' then
            begin
                Result.AuditHost := Value;
                if Value = '' then
                    Result.InvalidAuditFilter := True;
            end
            else if Name = 'status' then
            begin
                Result.AuditStatus := Value;
                if Value = '' then
                    Result.InvalidAuditFilter := True;
            end
            else if Name = 'fts' then
                Result.UseFTS := True
            else if Name = 'limit' then
                Result.Limit := StrToIntDef(Value, 0)
            else if Name = 'run' then
            begin
                Result.RunSnippetID := StrToIntDef(Value, -1);
                if Result.RunSnippetID <= 0 then
                    Result.RunSnippetID := -1;
            end
            else if (Name = 'dry-run') or (Name = 'dryrun') then
                Result.DryRun := True
            else if (Name = 'check-deny') or (Name = 'checkdeny') then
                Result.CheckDenyFile := Value
            else if Name = 'title' then
                Result.CheckDenyTitle := Value;
        end;

        Inc(I);
    end;
end;

function TCmdLineParams.HasConsoleCommand: Boolean;
begin
    Result := Migrate or Backup or CheckDB or Version or Help or Doctor or
        List or Hosts or (NewDB <> '') or (SearchQuery <> '') or (ExportPath <> '') or
        ExportAudit or (RunSnippetID <> 0) or (CheckDenyFile <> '');
end;

end.
