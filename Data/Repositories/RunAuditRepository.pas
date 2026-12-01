unit RunAuditRepository;

interface

uses
    Core.Entities.RunAudit,
    Core.Interfaces.Data,
    FireDAC.Comp.Client,
    RepositoryBase
    ;

type
    TRunAuditRepository = class(TRepositoryBase, IRunAuditRepository)
    public
        function BeginRun(const Start: TRunAuditStart): Int64;
        procedure FinishRun(RunID: Int64; const Finish: TRunAuditFinish);
        function Query(const Filter: TRunAuditFilter): TArray<TRunAuditRecord>;
    end;

implementation

uses
    FireDAC.Stan.Param,
    System.Classes,
    System.DateUtils,
    System.Generics.Collections,
    System.SysUtils
    ;

const
    SQL_BEGIN_RUN =
        'INSERT INTO snippet_runs (snippet_id, run_at, executed_by_user_id, ' +
        'command_snapshot, host_id, target_window_class, target_window_title, ' +
        'mode, status, started_at, chain_id, chain_step) ' +
        'VALUES (?, ?, NULLIF(?, 0), ?, NULLIF(?, 0), ?, ?, ?, ?, ?, ?, ?)';

    SQL_FINISH_RUN =
        'UPDATE snippet_runs SET status = ?, duration_ms = ?, ' +
        'local_exit_code = CASE WHEN ? <> 0 THEN ? ELSE NULL END, ' +
        'error = ? WHERE id = ?';

    SQL_SELECT =
        'SELECT r.id, r.snippet_id, COALESCE(s.title, '''') AS snippet_title, ' +
        'r.run_at, COALESCE(r.executed_by_user_id, 0) AS user_id, ' +
        'COALESCE(u.name, '''') AS user_name, COALESCE(r.host_id, 0) AS host_id, ' +
        'COALESCE(h.name, '''') AS host_name, r.command_snapshot, ' +
        'r.target_window_class, r.target_window_title, r.mode, r.status, ' +
        'r.started_at, r.duration_ms, r.local_exit_code, r.error, ' +
        'r.chain_id, r.chain_step ' +
        'FROM snippet_runs r ' +
        'LEFT JOIN snippets s ON s.id = r.snippet_id ' +
        'LEFT JOIN users u ON u.id = r.executed_by_user_id ' +
        'LEFT JOIN hosts h ON h.id = r.host_id';

    SQL_ORDER = ' ORDER BY r.run_at DESC, r.id DESC';

function TRunAuditRepository.BeginRun(const Start: TRunAuditStart): Int64;
var
    Params: TArray<Variant>;
    StartedAt: Int64;
begin
    StartedAt := Start.StartedAt;
    if StartedAt <= 0 then
        StartedAt := DateTimeToUnix(Now, False);

    Params := [
        Start.SnippetID,
        StartedAt,
        Start.UserID,
        Start.CommandSnapshot,
        Start.HostID,
        Start.TargetWindowClass,
        Start.TargetWindowTitle,
        RunModeToText(Start.Mode),
        RUN_STATUS_UNKNOWN,
        StartedAt,
        Start.ChainID,
        Start.ChainStep
    ];

    ExecuteSQL(SQL_BEGIN_RUN, Params);
    Result := ExecuteSQLScalar('SELECT last_insert_rowid()', []);
end;

procedure TRunAuditRepository.FinishRun(RunID: Int64; const Finish: TRunAuditFinish);
var
    Params: TArray<Variant>;
begin
    if RunID <= 0 then
        Exit;

    Params := [
        RunStatusToText(Finish.Status),
        Finish.DurationMs,
        Ord(Finish.LocalExitCodeSet),
        Finish.LocalExitCode,
        Finish.Error,
        RunID
    ];

    ExecuteSQL(SQL_FINISH_RUN, Params);
end;

function TRunAuditRepository.Query(const Filter: TRunAuditFilter): TArray<TRunAuditRecord>;
var
    Query: TFDQuery;
    SQL: string;
    Conditions: TStringList;
    List: TList<TRunAuditRecord>;
    Item: TRunAuditRecord;
begin
    Result := [];

    Conditions := TStringList.Create;
    Query := CreateQuery;
    List := TList<TRunAuditRecord>.Create;
    try
        if Filter.SnippetID > 0 then
            Conditions.Add('r.snippet_id = :snippet');
        if Filter.UserID > 0 then
            Conditions.Add('r.executed_by_user_id = :user');
        if Filter.HostID > 0 then
            Conditions.Add('r.host_id = :host_id');
        if not Trim(Filter.HostName).IsEmpty then
            Conditions.Add('h.name = :host_name COLLATE NOCASE');
        if Filter.FromEpoch > 0 then
            Conditions.Add('r.run_at >= :from_epoch');
        if Filter.ToEpoch > 0 then
            Conditions.Add('r.run_at <= :to_epoch');
        if Filter.HasStatus then
            Conditions.Add('r.status = :status');
        if Filter.ChainID > 0 then
            Conditions.Add('r.chain_id = :chain_id');
        if Filter.ChainStep > 0 then
            Conditions.Add('r.chain_step = :chain_step');

        SQL := SQL_SELECT;
        if Conditions.Count > 0 then
            SQL := SQL + ' WHERE ' + string.Join(' AND ', Conditions.ToStringArray);
        SQL := SQL + SQL_ORDER;
        if Filter.Limit > 0 then
            SQL := SQL + ' LIMIT :limit';

        Query.SQL.Text := SQL;
        if Filter.SnippetID > 0 then
            Query.ParamByName('snippet').AsInteger := Filter.SnippetID;
        if Filter.UserID > 0 then
            Query.ParamByName('user').AsInteger := Filter.UserID;
        if Filter.HostID > 0 then
            Query.ParamByName('host_id').AsLargeInt := Filter.HostID;
        if not Trim(Filter.HostName).IsEmpty then
            Query.ParamByName('host_name').AsString := Trim(Filter.HostName);
        if Filter.FromEpoch > 0 then
            Query.ParamByName('from_epoch').AsLargeInt := Filter.FromEpoch;
        if Filter.ToEpoch > 0 then
            Query.ParamByName('to_epoch').AsLargeInt := Filter.ToEpoch;
        if Filter.HasStatus then
            Query.ParamByName('status').AsString := RunStatusToText(Filter.Status);
        if Filter.ChainID > 0 then
            Query.ParamByName('chain_id').AsInteger := Filter.ChainID;
        if Filter.ChainStep > 0 then
            Query.ParamByName('chain_step').AsInteger := Filter.ChainStep;
        if Filter.Limit > 0 then
            Query.ParamByName('limit').AsInteger := Filter.Limit;

        Query.Open;
        while not Query.Eof do
        begin
            Item := Default(TRunAuditRecord);
            Item.ID := Query.FieldByName('id').AsLargeInt;
            Item.SnippetID := Query.FieldByName('snippet_id').AsInteger;
            Item.SnippetTitle := Query.FieldByName('snippet_title').AsString;
            Item.RunAt := Query.FieldByName('run_at').AsLargeInt;
            Item.UserID := Query.FieldByName('user_id').AsInteger;
            Item.UserName := Query.FieldByName('user_name').AsString;
            Item.HostID := Query.FieldByName('host_id').AsLargeInt;
            Item.HostName := Query.FieldByName('host_name').AsString;
            Item.CommandSnapshot := Query.FieldByName('command_snapshot').AsString;
            Item.TargetWindowClass := Query.FieldByName('target_window_class').AsString;
            Item.TargetWindowTitle := Query.FieldByName('target_window_title').AsString;
            Item.Mode := RunModeFromText(Query.FieldByName('mode').AsString);
            Item.Status := RunStatusFromText(Query.FieldByName('status').AsString);
            Item.StartedAt := Query.FieldByName('started_at').AsLargeInt;
            Item.DurationMs := Query.FieldByName('duration_ms').AsInteger;
            Item.LocalExitCodeSet := not Query.FieldByName('local_exit_code').IsNull;
            if Item.LocalExitCodeSet then
                Item.LocalExitCode := Query.FieldByName('local_exit_code').AsInteger;
            Item.Error := Query.FieldByName('error').AsString;
            Item.ChainID := Query.FieldByName('chain_id').AsInteger;
            Item.ChainStep := Query.FieldByName('chain_step').AsInteger;
            List.Add(Item);
            Query.Next;
        end;

        Result := List.ToArray;
    finally
        List.Free;
        Query.Free;
        Conditions.Free;
    end;
end;

end.
