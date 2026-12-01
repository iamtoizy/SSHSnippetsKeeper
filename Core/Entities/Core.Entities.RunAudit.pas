unit Core.Entities.RunAudit;

// Аудит запусков: строка журнала пишется на попытку печати и обновляется
// финальным статусом. Текст команды хранится уже после redaction, поэтому
// пароли и токены не попадают в БД даже при экспорте.

interface

uses
    System.SysUtils
    ;

type
    TRunMode = (rmReal, rmDryRun);
    TRunStatus = (rsTyped, rsFailed, rsBlocked, rsCanceled, rsUnknown);

const
    RUN_MODE_REAL = 'real';
    RUN_MODE_DRY_RUN = 'dry-run';

    RUN_STATUS_TYPED = 'typed';
    RUN_STATUS_FAILED = 'failed';
    RUN_STATUS_BLOCKED = 'blocked';
    RUN_STATUS_CANCELED = 'canceled';
    RUN_STATUS_UNKNOWN = 'unknown';

function RunModeToText(AMode: TRunMode): string;
function RunModeFromText(const AText: string): TRunMode;
function RunStatusToText(AStatus: TRunStatus): string;
function RunStatusFromText(const AText: string): TRunStatus;
function RunStatusIsKnown(const AText: string): Boolean;
function RunModeIsKnown(const AText: string): Boolean;

type
    // Данные, известные в момент старта попытки
    TRunAuditStart = record
        SnippetID: Integer;
        UserID: Integer;
        Mode: TRunMode;
        CommandSnapshot: string;
        HostID: Int64; // 0 = хост не определён
        TargetWindowClass: string;
        TargetWindowTitle: string;
        ChainID: Integer; // 0 = вне цепочки
        ChainStep: Integer; // 0 = шаг неизвестен
        StartedAt: Int64; // 0 = взять текущее время
    end;

    // Финальное состояние попытки
    TRunAuditFinish = record
        Status: TRunStatus;
        DurationMs: Integer;
        LocalExitCode: Integer;
        LocalExitCodeSet: Boolean;
        Error: string;
    end;

    TRunAuditFilter = record
        SnippetID: Integer; // 0 = все сниппеты
        UserID: Integer; // 0 = все пространства
        HostID: Int64; // 0 = все хосты
        HostName: string; // '' = все хосты; иначе имя хоста (без учёта регистра)
        FromEpoch: Int64; // 0 = без нижней границы
        ToEpoch: Int64; // 0 = без верхней границы
        Status: TRunStatus;
        HasStatus: Boolean;
        ChainID: Integer; // 0 = все цепочки (в т.ч. вне цепочек)
        ChainStep: Integer; // 0 = без фильтра по шагу
        Limit: Integer; // 0 = без ограничения
    end;

    TRunAuditRecord = record
        ID: Int64;
        SnippetID: Integer;
        SnippetTitle: string;
        RunAt: Int64;
        UserID: Integer;
        UserName: string;
        HostID: Int64;
        HostName: string;
        CommandSnapshot: string;
        TargetWindowClass: string;
        TargetWindowTitle: string;
        Mode: TRunMode;
        Status: TRunStatus;
        StartedAt: Int64;
        DurationMs: Integer;
        LocalExitCode: Integer;
        LocalExitCodeSet: Boolean;
        Error: string;
        ChainID: Integer;
        ChainStep: Integer;
    end;

implementation

function RunModeToText(AMode: TRunMode): string;
begin
    case AMode of
        rmDryRun: Result := RUN_MODE_DRY_RUN;
    else
        Result := RUN_MODE_REAL;
    end;
end;

function RunModeFromText(const AText: string): TRunMode;
begin
    if SameText(Trim(AText), RUN_MODE_DRY_RUN) then
        Result := rmDryRun
    else
        Result := rmReal;
end;

function RunModeIsKnown(const AText: string): Boolean;
begin
    Result := SameText(Trim(AText), RUN_MODE_REAL) or
        SameText(Trim(AText), RUN_MODE_DRY_RUN);
end;

function RunStatusToText(AStatus: TRunStatus): string;
begin
    case AStatus of
        rsTyped: Result := RUN_STATUS_TYPED;
        rsFailed: Result := RUN_STATUS_FAILED;
        rsBlocked: Result := RUN_STATUS_BLOCKED;
        rsCanceled: Result := RUN_STATUS_CANCELED;
    else
        Result := RUN_STATUS_UNKNOWN;
    end;
end;

function RunStatusFromText(const AText: string): TRunStatus;
begin
    if SameText(Trim(AText), RUN_STATUS_TYPED) then
        Result := rsTyped
    else if SameText(Trim(AText), RUN_STATUS_FAILED) then
        Result := rsFailed
    else if SameText(Trim(AText), RUN_STATUS_BLOCKED) then
        Result := rsBlocked
    else if SameText(Trim(AText), RUN_STATUS_CANCELED) then
        Result := rsCanceled
    else
        Result := rsUnknown;
end;

function RunStatusIsKnown(const AText: string): Boolean;
begin
    Result := SameText(Trim(AText), RUN_STATUS_TYPED) or
        SameText(Trim(AText), RUN_STATUS_FAILED) or
        SameText(Trim(AText), RUN_STATUS_BLOCKED) or
        SameText(Trim(AText), RUN_STATUS_CANCELED) or
        SameText(Trim(AText), RUN_STATUS_UNKNOWN);
end;

end.
