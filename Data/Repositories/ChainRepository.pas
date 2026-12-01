unit ChainRepository;

interface

uses
    Core.Entities.Chain,
    Core.Interfaces.Data,
    FireDAC.Comp.Client,
    RepositoryBase
    ;

type
    TChainRepository = class(TRepositoryBase, IChainRepository)
    public
        function GetAll(UserID: Integer = 0): TArray<TChainDTO>;
        function GetByID(ID: Integer): TChainDTO;
        function Add(const Chain: TChainDTO): Integer;
        procedure UpdateName(ID: Integer; const NewName: string);
        procedure UpdateAutoEnter(ID: Integer; AutoEnter: Boolean);
        procedure Delete(ID: Integer);
        function GetSteps(ChainID: Integer): TArray<TChainStepDTO>;
        procedure ReplaceSteps(ChainID: Integer; const Steps: TArray<TChainStepDTO>);
        function NameExists(const Name: string; UserID, ExcludeChainID: Integer): Boolean;
    end;

implementation

uses
    Data.DB,
    FireDAC.Stan.Param,
    System.Generics.Collections,
    System.SysUtils
    ;

{ TChainRepository }

function TChainRepository.GetAll(UserID: Integer = 0): TArray<TChainDTO>;
var
    Query: TFDQuery;
    List: TList<TChainDTO>;
    Chain: TChainDTO;
begin
    if not FConnection.Connected then Exit(Result);

    List := TList<TChainDTO>.Create;
    Query := CreateQuery;
    try
        if UserID > 0 then
            Query.Open('SELECT id, user_id, name, created_at, auto_enter FROM snippet_chains WHERE user_id = ? ORDER BY name COLLATE NOCASE', [UserID])
        else
            Query.Open('SELECT id, user_id, name, created_at, auto_enter FROM snippet_chains ORDER BY user_id, name COLLATE NOCASE');

        while not Query.Eof do
        begin
            Chain.ID := Query.FieldByName('id').AsInteger;
            Chain.UserID := Query.FieldByName('user_id').AsInteger;
            Chain.Name := Query.FieldByName('name').AsString;
            Chain.CreatedAt := Query.FieldByName('created_at').AsLargeInt;
            Chain.AutoEnter := Query.FieldByName('auto_enter').AsInteger <> 0;

            List.Add(Chain);
            Query.Next;
        end;
        Result := List.ToArray;
    finally
        List.Free;
        Query.Free;
    end;
end;

function TChainRepository.GetByID(ID: Integer): TChainDTO;
var
    Q: TFDQuery;
begin
    Result := Default(TChainDTO);

    if ID <= 0 then Exit;

    Q := CreateQuery;
    try
        Q.SQL.Text := 'SELECT id, user_id, name, created_at, auto_enter FROM snippet_chains WHERE id = :id';
        Q.ParamByName('id').AsInteger := ID;
        Q.Open;

        if not Q.Eof then
        begin
            Result.ID := Q.FieldByName('id').AsInteger;
            Result.UserID := Q.FieldByName('user_id').AsInteger;
            Result.Name := Q.FieldByName('name').AsString;
            Result.CreatedAt := Q.FieldByName('created_at').AsLargeInt;
            Result.AutoEnter := Q.FieldByName('auto_enter').AsInteger <> 0;
        end;
    finally
        Q.Free;
    end;
end;

function TChainRepository.Add(const Chain: TChainDTO): Integer;
var
    Q: TFDQuery;
begin
    Q := CreateQuery;
    try
        // last_insert_rowid вместо RETURNING id: FDE-сборка SQLite старше
        // 3.35 и RETURNING не знает; функция привязана к соединению,
        // поэтому гонок между потоками нет
        Q.SQL.Text := 'INSERT INTO snippet_chains (user_id, name) VALUES (:uid, :name)';
        Q.ParamByName('uid').AsInteger := Chain.UserID;
        Q.ParamByName('name').AsString := Chain.Name;
        ExecSQLWithRetry(Q);
        Result := Q.Connection.ExecSQLScalar('SELECT last_insert_rowid()');
    finally
        Q.Free;
    end;
end;

procedure TChainRepository.UpdateName(ID: Integer; const NewName: string);
var
    Q: TFDQuery;
begin
    Q := CreateQuery;
    try
        Q.SQL.Text := 'UPDATE snippet_chains SET name = :name WHERE id = :id';
        Q.ParamByName('name').AsString := NewName;
        Q.ParamByName('id').AsInteger := ID;
        ExecSQLWithRetry(Q);
    finally
        Q.Free;
    end;
end;

procedure TChainRepository.UpdateAutoEnter(ID: Integer; AutoEnter: Boolean);
var
    Q: TFDQuery;
begin
    Q := CreateQuery;
    try
        Q.SQL.Text := 'UPDATE snippet_chains SET auto_enter = :ae WHERE id = :id';
        Q.ParamByName('ae').AsInteger := Ord(AutoEnter);
        Q.ParamByName('id').AsInteger := ID;
        ExecSQLWithRetry(Q);
    finally
        Q.Free;
    end;
end;

procedure TChainRepository.Delete(ID: Integer);
var
    Q: TFDQuery;
begin
    Q := CreateQuery;
    try
        Q.SQL.Text := 'DELETE FROM snippet_chains WHERE id = :id';
        Q.ParamByName('id').AsInteger := ID;
        ExecSQLWithRetry(Q);
    finally
        Q.Free;
    end;
end;

function TChainRepository.GetSteps(ChainID: Integer): TArray<TChainStepDTO>;
var
    Query: TFDQuery;
    List: TList<TChainStepDTO>;
    Step: TChainStepDTO;
begin
    if not FConnection.Connected then Exit(Result);

    List := TList<TChainStepDTO>.Create;
    Query := CreateQuery;
    try
        Query.SQL.Text :=
            'SELECT s.id, s.chain_id, s.position, s.snippet_id, ' +
            'COALESCE(sn.title, '''') AS snippet_title, s.pause_ms, ' +
            'COALESCE(s.timeout_ms, 0) AS timeout_ms, ' +
            'COALESCE(s.target_window, '''') AS target_window, ' +
            'COALESCE(s.continue_on_error, 0) AS continue_on_error, ' +
            'COALESCE(s.vars, '''') AS vars ' +
            'FROM snippet_chain_steps s ' +
            'LEFT JOIN snippets sn ON sn.id = s.snippet_id ' +
            'WHERE s.chain_id = :cid ORDER BY s.position, s.id';
        Query.ParamByName('cid').AsInteger := ChainID;
        Query.Open;

        while not Query.Eof do
        begin
            Step.ID := Query.FieldByName('id').AsInteger;
            Step.ChainID := Query.FieldByName('chain_id').AsInteger;
            Step.Position := Query.FieldByName('position').AsInteger;
            Step.SnippetID := Query.FieldByName('snippet_id').AsInteger;
            Step.SnippetTitle := Query.FieldByName('snippet_title').AsString;
            Step.PauseMs := Query.FieldByName('pause_ms').AsInteger;
            Step.TimeoutMs := Query.FieldByName('timeout_ms').AsInteger;
            Step.TargetWindow := Query.FieldByName('target_window').AsString;
            Step.ContinueOnError := Query.FieldByName('continue_on_error').AsInteger <> 0;
            Step.Vars := Query.FieldByName('vars').AsString;

            List.Add(Step);
            Query.Next;
        end;
        Result := List.ToArray;
    finally
        List.Free;
        Query.Free;
    end;
end;

procedure TChainRepository.ReplaceSteps(ChainID: Integer; const Steps: TArray<TChainStepDTO>);
var
    Q: TFDQuery;
    I: Integer;
begin
    Q := CreateQuery;
    try
        FConnection.StartTransaction;
        try
            Q.SQL.Text := 'DELETE FROM snippet_chain_steps WHERE chain_id = :cid';
            Q.ParamByName('cid').AsInteger := ChainID;
            ExecSQLWithRetry(Q);

            Q.SQL.Text :=
                'INSERT INTO snippet_chain_steps ' +
                '(chain_id, position, snippet_id, pause_ms, timeout_ms, target_window, continue_on_error, vars) ' +
                'VALUES (:cid, :pos, :sid, :pause, :timeout, :twin, :coe, :vars)';
            for I := 0 to High(Steps) do
            begin
                Q.ParamByName('cid').AsInteger := ChainID;
                Q.ParamByName('pos').AsInteger := I;
                Q.ParamByName('sid').AsInteger := Steps[I].SnippetID;
                Q.ParamByName('pause').AsInteger := Steps[I].PauseMs;
                Q.ParamByName('timeout').AsInteger := Steps[I].TimeoutMs;
                Q.ParamByName('twin').AsString := Steps[I].TargetWindow;
                Q.ParamByName('coe').AsInteger := Ord(Steps[I].ContinueOnError);
                Q.ParamByName('vars').AsString := Steps[I].Vars;
                ExecSQLWithRetry(Q);
            end;

            FConnection.Commit;
        except
            FConnection.Rollback;
            raise;
        end;
    finally
        Q.Free;
    end;
end;

function TChainRepository.NameExists(const Name: string; UserID, ExcludeChainID: Integer): Boolean;
var
    Q: TFDQuery;
begin
    Q := CreateQuery;
    try
        Q.SQL.Text :=
            'SELECT COUNT(*) FROM snippet_chains ' +
            'WHERE name = :name AND user_id = :uid AND id <> :excl';
        Q.ParamByName('name').AsString := Name;
        Q.ParamByName('uid').AsInteger := UserID;
        Q.ParamByName('excl').AsInteger := ExcludeChainID;
        Q.Open;
        Result := Q.Fields[0].AsInteger > 0;
    finally
        Q.Free;
    end;
end;

end.
