unit SnippetRepository;

interface

uses
    Core.Entities.Snippet,
    Core.Entities.Tag,
    Core.Interfaces.Data,
    Common.QueryLanguage,
    FireDAC.Comp.Client,
    RepositoryBase,
    System.Generics.Collections
    ;

type
    TSnippetRepository = class(TRepositoryBase, ISnippetRepository)
    private
        procedure InternalUpdateTags(SnippetID: Integer; const TagIDs: TArray<Integer>);
        function InternalLoadSnippets(const SQL: string; const Params: array of Variant): TArray<TSnippetDTO>;
        function GetSnippetTagsBatch(const SnippetIDs: TArray<Integer>): TDictionary<Integer, TArray<TTagDTO>>;
    public
        function Add(const Snippet: TSnippetDTO): Integer;
        procedure Update(const Snippet: TSnippetDTO);
        procedure Delete(ID: Integer);
        function GetById(ID: Integer): TSnippetDTO;
        function GetSnippetHeadersByIDs(const SnippetIDs: TArray<Integer>): TDictionary<Integer, TSnippetHeaderDTO>;
        function GetSnippetContentsByIDs(const SnippetIDs: TArray<Integer>): TDictionary<Integer, string>;
        function GetAll(UserID: Integer = 0): TArray<TSnippetDTO>;
        function GetSnippetByCategory(const CategoryID, UserID: Integer): TArray<TSnippetDTO>;
        procedure RecordRun(SnippetID: Integer; UserID: Integer);
        function GetLastRunBatch(const SnippetIDs: TArray<Integer>): TDictionary<Integer, Int64>;
        function GetSnippetTags(SnippetID: Integer): TArray<TTagDTO>;
        function GetSnippetsByTag(const TagID: Integer): TArray<TSnippetDTO>;
        function GetSnippetsByTags(const TagIDs: TArray<Integer>; MatchAll: Boolean = False): TArray<TSnippetDTO>;
        function SearchByMaskFTS(const Mask: string; UserID: Integer = 0): TArray<TSnippetDTO>;
        function SearchByMaskSimple(const Mask: string; UserID: Integer = 0): TArray<TSnippetDTO>;
        function SearchAdvanced(const Query: TStructuredQuery; UseFTS: Boolean; UserID: Integer = 0): TArray<TSnippetDTO>;
        procedure UpdateTags(SnippetID: Integer; const TagIDs: TArray<Integer>);
        function AddWithTags(const Snippet: TSnippetDTO; const TagIDs: TArray<Integer>): Integer;
        procedure UpdateWithTags(const Snippet: TSnippetDTO; const TagIDs: TArray<Integer>);
        procedure MoveToWorkspace(SnippetID, NewUserID, NewCategoryID: Integer);
        function GetRecentSnippets(UserID: Integer; Limit: Integer): TArray<TSnippetDTO>;
        function GetTopSnippets(UserID: Integer; Limit: Integer): TArray<TSnippetDTO>;
        function GetSnippetCountByCategory(UserID: Integer): TDictionary<Integer, Integer>;
        function GetFavorites(UserID: Integer): TArray<TSnippetDTO>;
        function GetFavoriteOrder(UserID: Integer): TArray<Integer>;
        function IsFavorite(SnippetID, UserID: Integer): Boolean;
        procedure AddFavorite(SnippetID, UserID: Integer);
        procedure RemoveFavorite(SnippetID, UserID: Integer);
        procedure MoveFavorite(SnippetID, UserID, NewPosition: Integer);
        function GetLastRunSnippetID(UserID: Integer): Integer;
    end;

implementation

uses
    Common.Consts,
    Common.Localization,
    Common.SnippetLanguages,
    Data.DB,
    FireDAC.Stan.Param,
    System.Classes,
    System.SysUtils,
    System.Variants
    ;

const
    // Полный список колонок snippets для SELECT, питающих InternalLoadSnippets.
    // Новая колонка: миграция -> эти две константы -> парсер в
    // InternalLoadSnippets, иначе FieldByName бросит "Field not found"
    SQL_SNIPPET_COLS = 'id, user_id, title, content, comment, category_id, created_at, updated_at, language, language_locked, is_security_ignored';
    // То же для запросов с алиасом s (JOIN'ы)
    SQL_SNIPPET_COLS_S = 's.id, s.user_id, s.title, s.content, s.comment, s.category_id, s.created_at, s.updated_at, s.language, s.language_locked, s.is_security_ignored';
    SQL_GET_ALL_SNIPPETS_BASE = 'SELECT ' + SQL_SNIPPET_COLS + ' FROM snippets';
    SQL_ADD_SNIPPET = 'INSERT INTO snippets (user_id, category_id, title, content, comment, language, language_locked, is_security_ignored, created_at, updated_at) ' +
            'VALUES (:user_id, :cat_id, :title, :content, :comment, :language, :language_locked, :is_security_ignored, :created_at, :updated_at)';
    SQL_DELETE_SNIPPET = 'DELETE FROM snippets WHERE id = :id';
    SQL_UPDATE_SNIPPET = 'UPDATE snippets SET title = :title, content = :content, ' +
        'comment = :comment, category_id = :category_id, language = :language, language_locked = :language_locked, is_security_ignored = :is_security_ignored, updated_at = :updated_at ' +
        'WHERE id = :id';
    SQL_UPDATE_TAGS_DELETE_QUERY = 'DELETE FROM snippet_tags WHERE snippet_id = :id';
    SQL_UPDATE_TAGS_INSERT_QUERY = 'INSERT INTO snippet_tags (snippet_id, tag_id) VALUES (:snip_id, :tag_id)';
    SQL_SELECT_SNIPPETS_BY_ID = 'SELECT ' + SQL_SNIPPET_COLS + ' FROM snippets WHERE id = ?';
    SQL_SELECT_SNIPPETS_BY_CATEGORY =
        'SELECT ' + SQL_SNIPPET_COLS + ' FROM snippets WHERE category_id = ? ORDER BY title';
    SQL_SELECT_SNIPPETS_BY_CATEGORY_USER =
        'SELECT ' + SQL_SNIPPET_COLS + ' FROM snippets WHERE category_id = ? AND user_id = ? ORDER BY title';
    SQL_SELECT_SNIPPETS_BY_TAG =
        'SELECT ' + SQL_SNIPPET_COLS_S + ' ' +
        'FROM snippets s ' +
        'JOIN snippet_tags st ON s.id = st.snippet_id ' +
        'WHERE st.tag_id = ? ' +
        'ORDER BY s.title';
    SQL_SELECT_SNIPPET_TAGS = 'SELECT t.id, t.name FROM tags t JOIN snippet_tags st ON t.id = st.tag_id WHERE st.snippet_id = :SnippetID ORDER BY t.name';
    SQL_RECORD_RUN = 'INSERT INTO snippet_runs (snippet_id, run_at, executed_by_user_id) VALUES (?, strftime(''%s'', ''now''), ?)';
    SQL_RECORD_RUN_NO_USER = 'INSERT INTO snippet_runs (snippet_id, run_at, executed_by_user_id) VALUES (?, strftime(''%s'', ''now''), NULL)';
    SQL_GET_SNIPPET_BY_CATEGORY_ID_WITH_USER_ID = 'SELECT category_id, COUNT(*) AS cnt FROM snippets WHERE user_id = ? GROUP BY category_id';
    SQL_GET_SNIPPET_BY_CATEGORY_ID_NO_USER_ID = 'SELECT category_id, COUNT(*) AS cnt FROM snippets GROUP BY category_id';
    SQL_GET_TOP_SNIPPETS =
        'SELECT ' + SQL_SNIPPET_COLS_S + ' ' +
        'FROM snippets s ' +
        'JOIN snippet_stats st ON st.snippet_id = s.id ' +
        'WHERE s.user_id = ? ' +
        'ORDER BY st.exec_count DESC, st.last_exec_at DESC ' +
        'LIMIT ?';
    SQL_GET_TOP_SNIPPETS_ALL =
        'SELECT ' + SQL_SNIPPET_COLS_S + ' ' +
        'FROM snippets s ' +
        'JOIN snippet_stats st ON st.snippet_id = s.id ' +
        'ORDER BY st.exec_count DESC, st.last_exec_at DESC ' +
        'LIMIT ?';
    SQL_GET_RECENT_SNIPPETS =
        'SELECT ' + SQL_SNIPPET_COLS_S + ' ' +
        'FROM snippets s ' +
        'JOIN snippet_stats st ON st.snippet_id = s.id ' +
        'WHERE s.user_id = ? ' +
        'ORDER BY st.last_exec_at DESC ' +
        'LIMIT ?';
    SQL_GET_RECENT_SNIPPETS_ALL =
        'SELECT ' + SQL_SNIPPET_COLS_S + ' ' +
        'FROM snippets s ' +
        'JOIN snippet_stats st ON st.snippet_id = s.id ' +
        'ORDER BY st.last_exec_at DESC ' +
        'LIMIT ?';

    SQL_SELECT_SNIPPETS_BY_TAGS_ANY =
        'SELECT DISTINCT ' + SQL_SNIPPET_COLS_S + ' ' +
        'FROM snippets s ' +
        'JOIN snippet_tags st ON s.id = st.snippet_id ' +
        'WHERE st.tag_id IN (%s) ' +
        'ORDER BY s.title';

    SQL_SELECT_SNIPPETS_BY_TAGS_ALL =
        'SELECT ' + SQL_SNIPPET_COLS_S + ' ' +
        'FROM snippets s ' +
        'JOIN snippet_tags st ON s.id = st.snippet_id ' +
        'WHERE st.tag_id IN (%s) ' +
        'GROUP BY s.id ' +
        'HAVING COUNT(DISTINCT st.tag_id) = %d ' +
        'ORDER BY s.title';

    SQL_GET_FAVORITES_ALL =
        'SELECT ' + SQL_SNIPPET_COLS_S + ' ' +
        'FROM snippet_favorites f ' +
        'JOIN snippets s ON s.id = f.snippet_id ' +
        'ORDER BY f.user_id, f.sort_order, f.created_at';
    SQL_GET_FAVORITES_BY_USER =
        'SELECT ' + SQL_SNIPPET_COLS_S + ' ' +
        'FROM snippet_favorites f ' +
        'JOIN snippets s ON s.id = f.snippet_id ' +
        'WHERE f.user_id = ? ' +
        'ORDER BY f.sort_order, f.created_at';
    SQL_GET_FAVORITE_ORDER = 'SELECT snippet_id FROM snippet_favorites WHERE user_id = ? ORDER BY sort_order, created_at';
    SQL_GET_FAVORITE_ORDER_ALL = 'SELECT snippet_id FROM snippet_favorites ORDER BY user_id, sort_order, created_at';
    // Пары (snippet_id, user_id) для глобального переноса: UPDATE обязан быть
    // user-scoped, т.к. PK (user_id, snippet_id) допускает один snippet_id
    // в избранном у нескольких пользователей
    SQL_GET_FAVORITE_ORDER_ALL_PAIRS = 'SELECT snippet_id, user_id FROM snippet_favorites ORDER BY user_id, sort_order, created_at';
    SQL_IS_FAVORITE = 'SELECT COUNT(*) FROM snippet_favorites WHERE user_id = ? AND snippet_id = ?';
    SQL_ADD_FAVORITE =
        'INSERT OR IGNORE INTO snippet_favorites (user_id, snippet_id, sort_order) ' +
        'VALUES (?, ?, (SELECT COALESCE(MAX(sort_order) + 1, 0) FROM snippet_favorites WHERE user_id = ?))';
    SQL_REMOVE_FAVORITE = 'DELETE FROM snippet_favorites WHERE user_id = ? AND snippet_id = ?';
    SQL_UPDATE_FAVORITE_ORDER = 'UPDATE snippet_favorites SET sort_order = :ord WHERE snippet_id = :sid AND user_id = :uid';
    SQL_GET_LAST_RUN =
        'SELECT snippet_id FROM snippet_runs WHERE executed_by_user_id = ? ORDER BY run_at DESC, id DESC LIMIT 1';
    SQL_GET_LAST_RUN_NO_USER = 'SELECT snippet_id FROM snippet_runs ORDER BY run_at DESC, id DESC LIMIT 1';

function SanitizeFTS5(const Input: string): string;
var
    C: Char;
    Sb: TStringBuilder;
begin
    if Input = '' then
        Exit('');

    Sb := TStringBuilder.Create;
    try
        for C in Input do
        begin
            // Удаляем или заменяем на пробел зарезервированные символы FTS5
            // В FTS5 спецсимволы: * ^ " ' [ ] ( ) { } : + - ~
            if CharInSet(C, ['*', '^', '"', '''', '[', ']', '(', ')', '{', '}', ':', '+', '-', '~']) then
                Sb.Append(' ')
            else
                Sb.Append(C);
        end;
        // Убираем двойные пробелы и пробелы по краям
        Result := Trim(Sb.ToString);
        while Result.IndexOf('  ') >= 0 do
            Result := Result.Replace('  ', ' ');
    finally
        Sb.Free;
    end;
end;

procedure TSnippetRepository.Delete(ID: Integer);
var
    Q: TFDQuery;
begin
    Q := CreateQuery;
    try
        // Каскадно удалятся: snippet_tags, snippet_runs, snippet_stats,
        // FTS записи (благодаря триггерам и ON DELETE CASCADE)
        Q.SQL.Text := SQL_DELETE_SNIPPET;
        Q.ParamByName('id').AsInteger := ID;
        ExecSQLWithRetry(Q);
    finally
        Q.Free;
    end;
end;

function TSnippetRepository.GetAll(UserID: Integer = 0): TArray<TSnippetDTO>;
var
    SQL: string;
begin
    SQL := SQL_GET_ALL_SNIPPETS_BASE;
    if UserID > 0 then
        Result := InternalLoadSnippets(SQL + ' WHERE user_id = ? ORDER BY title', [UserID])
    else
        Result := InternalLoadSnippets(SQL + ' ORDER BY title', []);
end;

function TSnippetRepository.GetById(ID: Integer): TSnippetDTO;
var
    Arr: TArray<TSnippetDTO>;
begin
    Arr := InternalLoadSnippets(SQL_SELECT_SNIPPETS_BY_ID, [ID]);
    if Length(Arr) > 0 then
        Exit(Arr[0]);
    Result := Default(TSnippetDTO);
end;

function TSnippetRepository.GetSnippetHeadersByIDs(const SnippetIDs: TArray<Integer>): TDictionary<Integer, TSnippetHeaderDTO>;
const
    MAX_PARAMS = 900; // Защита от лимита SQLite
var
    Query: TFDQuery;
    Map: TDictionary<Integer, TSnippetHeaderDTO>;
    i, ChunkStart, ChunkEnd, ChunkLen: Integer;
    ParamName: string;
    SQL: TStringBuilder;
    Header: TSnippetHeaderDTO;
begin
    Result := nil;

    if Length(SnippetIDs) = 0 then
        Exit;

    Map := TDictionary<Integer, TSnippetHeaderDTO>.Create;
    try
        ChunkStart := 0;
        while ChunkStart < Length(SnippetIDs) do
        begin
            ChunkEnd := ChunkStart + MAX_PARAMS;
            if ChunkEnd > Length(SnippetIDs) then
                ChunkEnd := Length(SnippetIDs);
            ChunkLen := ChunkEnd - ChunkStart;

            Query := CreateQuery;
            SQL := TStringBuilder.Create;
            try
                SQL.Append('SELECT id, user_id, title, category_id FROM snippets WHERE id IN (');
                for i := 0 to ChunkLen - 1 do
                begin
                    ParamName := 'id' + i.ToString;
                    SQL.Append(':' + ParamName);
                    if i < ChunkLen - 1 then
                        SQL.Append(',');
                end;
                SQL.Append(')');

                Query.SQL.Text := SQL.ToString;
                for i := 0 to ChunkLen - 1 do
                    Query.ParamByName('id' + i.ToString).AsInteger := SnippetIDs[ChunkStart + i];

                Query.Open;
                while not Query.Eof do
                begin
                    Header.ID := Query.FieldByName('id').AsInteger;
                    Header.UserID := Query.FieldByName('user_id').AsInteger;
                    Header.Title := Query.FieldByName('title').AsString;
                    Header.CategoryID := Query.FieldByName('category_id').AsInteger;
                    Map.AddOrSetValue(Header.ID, Header);
                    Query.Next;
                end;
            finally
                SQL.Free;
                Query.Free;
            end;

            ChunkStart := ChunkEnd;
        end;

        Result := Map;
    except
        Map.Free;
        raise;
    end;
end;

function TSnippetRepository.GetSnippetContentsByIDs(const SnippetIDs: TArray<Integer>): TDictionary<Integer, string>;
const
    MAX_PARAMS = 900; // Защита от лимита SQLite
var
    Query: TFDQuery;
    Map: TDictionary<Integer, string>;
    i, ChunkStart, ChunkEnd, ChunkLen: Integer;
    ParamName: string;
    SQL: TStringBuilder;
begin
    Result := nil;

    if Length(SnippetIDs) = 0 then
        Exit;

    Map := TDictionary<Integer, string>.Create;
    try
        ChunkStart := 0;
        while ChunkStart < Length(SnippetIDs) do
        begin
            ChunkEnd := ChunkStart + MAX_PARAMS;
            if ChunkEnd > Length(SnippetIDs) then
                ChunkEnd := Length(SnippetIDs);
            ChunkLen := ChunkEnd - ChunkStart;

            Query := CreateQuery;
            SQL := TStringBuilder.Create;
            try
                SQL.Append('SELECT id, content FROM snippets WHERE id IN (');
                for i := 0 to ChunkLen - 1 do
                begin
                    ParamName := 'id' + i.ToString;
                    SQL.Append(':' + ParamName);
                    if i < ChunkLen - 1 then
                        SQL.Append(',');
                end;
                SQL.Append(')');

                Query.SQL.Text := SQL.ToString;
                for i := 0 to ChunkLen - 1 do
                    Query.ParamByName('id' + i.ToString).AsInteger := SnippetIDs[ChunkStart + i];

                Query.Open;
                while not Query.Eof do
                begin
                    Map.AddOrSetValue(Query.FieldByName('id').AsInteger,
                        Query.FieldByName('content').AsString);
                    Query.Next;
                end;
            finally
                SQL.Free;
                Query.Free;
            end;

            ChunkStart := ChunkEnd;
        end;

        Result := Map;
    except
        Map.Free;
        raise;
    end;
end;

function TSnippetRepository.GetSnippetsByTag(const TagID: Integer): TArray<TSnippetDTO>;
begin
    Result := InternalLoadSnippets(SQL_SELECT_SNIPPETS_BY_TAG, [TagID]);
end;

function TSnippetRepository.GetSnippetsByTags(const TagIDs: TArray<Integer>; MatchAll: Boolean = False): TArray<TSnippetDTO>;
var
    Sb: TStringBuilder;
    I: Integer;
    Placeholders, SQL: string;
    Params: array of Variant;
begin
    if Length(TagIDs) = 0 then
        Exit(nil);

    // Собираем плейсхолдеры для IN (...); значения передаются через параметрический биндинг
    Sb := TStringBuilder.Create;
    try
        for I := 0 to High(TagIDs) do
        begin
            Sb.Append('?');
            if I < High(TagIDs) then
                Sb.Append(',');
        end;
        Placeholders := Sb.ToString;
    finally
        Sb.Free;
    end;

    SetLength(Params, Length(TagIDs));
    for I := 0 to High(TagIDs) do
        Params[I] := TagIDs[I];

    if MatchAll then
        SQL := Format(SQL_SELECT_SNIPPETS_BY_TAGS_ALL, [Placeholders, Length(TagIDs)])
    else
        SQL := Format(SQL_SELECT_SNIPPETS_BY_TAGS_ANY, [Placeholders]);

    Result := InternalLoadSnippets(SQL, Params);
end;

function TSnippetRepository.GetSnippetTags(SnippetID: Integer): TArray<TTagDTO>;
var
    Query: TFDQuery;
    Tag: TTagDTO;
    List: TList<TTagDTO>;
begin
    List := TList<TTagDTO>.Create;
    Query := CreateQuery;
    try
        Query.SQL.Text := SQL_SELECT_SNIPPET_TAGS;
        Query.ParamByName('SnippetID').AsInteger := SnippetID;
        Query.Open;

        while not Query.Eof do
        begin
            Tag.ID := Query.FieldByName('id').AsInteger;
            Tag.Name := Query.FieldByName('name').AsString;
            List.Add(Tag);
            Query.Next;
        end;
        Result := List.ToArray;
    finally
        List.Free;
        Query.Free;
    end;
end;

function TSnippetRepository.GetSnippetTagsBatch(const SnippetIDs: TArray<Integer>): TDictionary<Integer, TArray<TTagDTO>>;
const
    MAX_PARAMS = 900; // Защита от лимита SQLite
var
    Query: TFDQuery;
    Map: TDictionary<Integer, TList<TTagDTO>>;
    i, ChunkStart, ChunkEnd: Integer;
    Key: Integer;
    Tag: TTagDTO;
    ParamName: string;
    SQL: TStringBuilder;
    ChunkIDs: TArray<Integer>;
begin
    Result := nil;

    if Length(SnippetIDs) = 0 then
        Exit;

    Map := TDictionary<Integer, TList<TTagDTO>>.Create;
    try
        // ✅ Разбиваем на чанки
        ChunkStart := 0;
        while ChunkStart < Length(SnippetIDs) do
        begin
            ChunkEnd := ChunkStart + MAX_PARAMS;
            if ChunkEnd > Length(SnippetIDs) then
                ChunkEnd := Length(SnippetIDs);

            SetLength(ChunkIDs, ChunkEnd - ChunkStart);
            for i := ChunkStart to ChunkEnd - 1 do
                ChunkIDs[i - ChunkStart] := SnippetIDs[i];

            Query := CreateQuery;
            SQL := TStringBuilder.Create;
            try
                SQL.Append('SELECT st.snippet_id, t.id, t.name ');
                SQL.Append('FROM snippet_tags st ');
                SQL.Append('JOIN tags t ON t.id = st.tag_id ');
                SQL.Append('WHERE st.snippet_id IN (');

                for i := 0 to High(ChunkIDs) do
                begin
                    ParamName := 'id' + i.ToString;
                    SQL.Append(':' + ParamName);
                    if i < High(ChunkIDs) then
                        SQL.Append(',');
                end;

                SQL.Append(') ORDER BY t.name');

                Query.SQL.Text := SQL.ToString;

                for i := 0 to High(ChunkIDs) do
                begin
                    ParamName := 'id' + i.ToString;
                    Query.ParamByName(ParamName).AsInteger := ChunkIDs[i];
                end;

                Query.Open;

                while not Query.Eof do
                begin
                    Key := Query.FieldByName('snippet_id').AsInteger;

                    if not Map.ContainsKey(Key) then
                        Map.Add(Key, TList<TTagDTO>.Create);

                    Tag.ID := Query.FieldByName('id').AsInteger;
                    Tag.Name := Query.FieldByName('name').AsString;

                    Map[Key].Add(Tag);
                    Query.Next;
                end;
            finally
                SQL.Free;
                Query.Free;
            end;

            ChunkStart := ChunkEnd;
        end;

        // Преобразуем в результат
        var MappedData := TDictionary<Integer, TArray<TTagDTO>>.Create;
        for Key in Map.Keys do
            MappedData.Add(Key, Map[Key].ToArray);
        Result := MappedData;   // На случай исключения юзаю временную переменную
    finally
        for Key in Map.Keys do
            Map[Key].Free;
        Map.Free;
    end;
end;

function TSnippetRepository.GetLastRunBatch(const SnippetIDs: TArray<Integer>): TDictionary<Integer, Int64>;
const
    MAX_PARAMS = 900; // Защита от лимита SQLite
var
    Query: TFDQuery;
    Map: TDictionary<Integer, Int64>;
    i, ChunkStart, ChunkEnd: Integer;
    ParamName: string;
    SQL: TStringBuilder;
begin
    Result := nil;

    if Length(SnippetIDs) = 0 then
        Exit;

    Map := TDictionary<Integer, Int64>.Create;
    try
        ChunkStart := 0;
        while ChunkStart < Length(SnippetIDs) do
        begin
            ChunkEnd := ChunkStart + MAX_PARAMS;
            if ChunkEnd > Length(SnippetIDs) then
                ChunkEnd := Length(SnippetIDs);

            Query := CreateQuery;
            SQL := TStringBuilder.Create;
            try
                SQL.Append('SELECT snippet_id, last_exec_at FROM snippet_stats ');
                SQL.Append('WHERE last_exec_at IS NOT NULL AND snippet_id IN (');

                for i := ChunkStart to ChunkEnd - 1 do
                begin
                    ParamName := 'id' + i.ToString;
                    SQL.Append(':' + ParamName);
                    if i < ChunkEnd - 1 then
                        SQL.Append(',');
                end;

                SQL.Append(')');

                Query.SQL.Text := SQL.ToString;

                for i := ChunkStart to ChunkEnd - 1 do
                    Query.ParamByName('id' + i.ToString).AsInteger := SnippetIDs[i];

                Query.Open;

                while not Query.Eof do
                begin
                    Map.AddOrSetValue(Query.FieldByName('snippet_id').AsInteger,
                        Query.FieldByName('last_exec_at').AsLargeInt);
                    Query.Next;
                end;
            finally
                SQL.Free;
                Query.Free;
            end;

            ChunkStart := ChunkEnd;
        end;

        Result := Map;
    except
        Map.Free;
        raise;
    end;
end;

function TSnippetRepository.InternalLoadSnippets(const SQL: string; const Params: array of Variant): TArray<TSnippetDTO>;
var
    Query: TFDQuery;
    List: TList<TSnippetDTO>;
    IDList: TList<Integer>;
    TagMap: TDictionary<Integer, TArray<TTagDTO>>;
    Snip: TSnippetDTO;
    I: Integer;
begin
    Result := [];

    List := TList<TSnippetDTO>.Create;
    IDList := TList<Integer>.Create;
    Query := CreateQuery;
    TagMap := nil;

    try
        // Проверка внутри try: иначе ранний выход оставлял запрос
        // и оба списка неосвобождёнными (утечка на каждом вызове
        // до открытия базы)
        if not Assigned(Query.Connection) then
            Exit(Result);

        Query.SQL.Text := SQL;
        SetQueryParams(Query, Params);
        Query.Open;

        while not Query.Eof do
        begin
            // Обнуляем запись: непронумерованные Boolean-поля иначе содержат
            // мусор стека (регрессия ложного "обнаружены изменения" в форме
            // редактирования: нечитанное is_security_ignored давало != 0)
            Snip := Default(TSnippetDTO);
            Snip.ID := Query.FieldByName('id').AsInteger;
            Snip.UserID := Query.FieldByName('user_id').AsInteger;
            Snip.Title := Query.FieldByName('title').AsString;
            Snip.Content := Query.FieldByName('content').AsString;
            Snip.Comment := Query.FieldByName('comment').AsString;
            Snip.CategoryID := Query.FieldByName('category_id').AsInteger;
            Snip.CreatedAt := Query.FieldByName('created_at').AsLargeInt;
            Snip.UpdatedAt := Query.FieldByName('updated_at').AsLargeInt;
            Snip.Language := NormalizeSnippetLanguage(Query.FieldByName('language').AsString);
            Snip.LanguageLocked := Query.FieldByName('language_locked').AsInteger <> 0;
            Snip.IsSecurityCheckIgnored := Query.FieldByName('is_security_ignored').AsInteger <> 0;
            Snip.Tags := [];

            List.Add(Snip);
            IDList.Add(Snip.ID);

            Query.Next;
        end;

        TagMap := GetSnippetTagsBatch(IDList.ToArray);

        if Assigned(TagMap) then
            for i := 0 to List.Count - 1 do
                if TagMap.ContainsKey(List[i].ID) then
                begin
                    Snip := List[i];
                    Snip.Tags := TagMap[List[i].ID];
                    List[i] := Snip;
                end;

        Result := List.ToArray;
    finally
        Query.Free;
        List.Free;
        IDList.Free;

        if Assigned(TagMap) then
            TagMap.Free;
    end;
end;

procedure TSnippetRepository.Update(const Snippet: TSnippetDTO);
var
    Q: TFDQuery;
begin
    Q := CreateQuery;
    try
        Q.SQL.Text := SQL_UPDATE_SNIPPET;
        Q.ParamByName('title').AsString := Snippet.Title;
        Q.ParamByName('content').AsString := Snippet.Content;
        Q.ParamByName('comment').AsString := Snippet.Comment;
        Q.ParamByName('language').AsString := NormalizeSnippetLanguage(Snippet.Language);
        Q.ParamByName('language_locked').AsInteger := Ord(Snippet.LanguageLocked);
        Q.ParamByName('is_security_ignored').AsInteger := Ord(Snippet.IsSecurityCheckIgnored);
        Q.ParamByName('category_id').AsInteger := Snippet.CategoryID;
        Q.ParamByName('updated_at').AsLargeInt := Snippet.UpdatedAt;
        Q.ParamByName('id').AsInteger := Snippet.ID;
        ExecSQLWithRetry(Q);
    finally
        Q.Free;
    end;
end;

procedure TSnippetRepository.InternalUpdateTags(SnippetID: Integer; const TagIDs: TArray<Integer>);
var
    Q, QTags: TFDQuery;
    I: Integer;
begin
    // Удаляем все старые связи
    Q := CreateQuery;
    try
        Q.SQL.Text := SQL_UPDATE_TAGS_DELETE_QUERY;
        Q.ParamByName('id').AsInteger := SnippetID;
        ExecSQLWithRetry(Q);
    finally
        Q.Free;
    end;

    // Добавляем новые связи одним пакетом Array DML вместо N отдельных вставок
    if Length(TagIDs) > 0 then
    begin
        QTags := CreateQuery;
        try
            QTags.SQL.Text := SQL_UPDATE_TAGS_INSERT_QUERY;
            QTags.Params.ArraySize := Length(TagIDs);
            for I := 0 to High(TagIDs) do
            begin
                QTags.ParamByName('snip_id').AsIntegers[I] := SnippetID;
                QTags.ParamByName('tag_id').AsIntegers[I] := TagIDs[I];
            end;
            ExecuteArrayWithRetry(QTags);
        finally
            QTags.Free;
        end;
    end;
end;

procedure TSnippetRepository.UpdateTags(SnippetID: Integer; const TagIDs: TArray<Integer>);
begin
    // Удаление старых и вставка новых связей - один атомарный шаг: сбой
    // в середине иначе оставляет сниппет вообще без тегов
    FConnection.StartTransaction;
    try
        InternalUpdateTags(SnippetID, TagIDs);
        FConnection.Commit;
    except
        FConnection.Rollback;
        raise;
    end;
end;

function TSnippetRepository.AddWithTags(const Snippet: TSnippetDTO; const TagIDs: TArray<Integer>): Integer;
begin
    FConnection.StartTransaction;
    try
        Result := Add(Snippet);
        InternalUpdateTags(Result, TagIDs);
        FConnection.Commit;
    except
        FConnection.Rollback;
        raise;
    end;
end;

procedure TSnippetRepository.UpdateWithTags(const Snippet: TSnippetDTO; const TagIDs: TArray<Integer>);
begin
    FConnection.StartTransaction;
    try
        Update(Snippet);
        InternalUpdateTags(Snippet.ID, TagIDs);
        FConnection.Commit;
    except
        FConnection.Rollback;
        raise;
    end;
end;

procedure TSnippetRepository.MoveToWorkspace(SnippetID, NewUserID, NewCategoryID: Integer);
var
    OldUserID: Variant;
begin
    OldUserID := FConnection.ExecSQLScalar('SELECT user_id FROM snippets WHERE id = ?', [SnippetID]);
    if VarIsNull(OldUserID) or (Integer(OldUserID) = 0) then
        raise Exception.Create(TUIStateLoader.GetMessage('Snippet.NotFoundByID', [SnippetID.ToString]));

    FConnection.StartTransaction;
    try
        if (Integer(OldUserID) <> NewUserID) and (Integer(FConnection.ExecSQLScalar(
            'SELECT EXISTS(SELECT 1 FROM snippet_window_rule_sets WHERE snippet_id = ?)', [SnippetID])) <> 0) then
            raise Exception.Create(TUIStateLoader.GetMessage('Terminal.TargetSetMoveBlocked'));
        ExecuteSQL('UPDATE snippets SET user_id = ?, category_id = ? WHERE id = ?',
            [NewUserID, NewCategoryID, SnippetID]);

        ExecuteSQL('UPDATE OR IGNORE snippet_favorites SET user_id = ? WHERE snippet_id = ? AND user_id = ?',
            [NewUserID, SnippetID, Integer(OldUserID)]);

        ExecuteSQL('DELETE FROM snippet_favorites WHERE snippet_id = ? AND user_id = ?',
            [SnippetID, Integer(OldUserID)]);

        FConnection.Commit;
    except
        FConnection.Rollback;
        raise;
    end;
end;

function TSnippetRepository.Add(const Snippet: TSnippetDTO): Integer;
var
    Q: TFDQuery;
    SnippetID: Integer;
begin
    // Вставка сниппета
    Q := CreateQuery;
    try
        Q.SQL.Text := SQL_ADD_SNIPPET;
        Q.ParamByName('user_id').AsInteger := Snippet.UserID;
        Q.ParamByName('cat_id').AsInteger := Snippet.CategoryID;
        Q.ParamByName('title').AsString := Snippet.Title;
        Q.ParamByName('content').AsString := Snippet.Content;
        Q.ParamByName('comment').AsString := Snippet.Comment;
        Q.ParamByName('language').AsString := NormalizeSnippetLanguage(Snippet.Language);
        Q.ParamByName('language_locked').AsInteger := Ord(Snippet.LanguageLocked);
        Q.ParamByName('is_security_ignored').AsInteger := Ord(Snippet.IsSecurityCheckIgnored);
        Q.ParamByName('created_at').AsLargeInt := Snippet.CreatedAt;
        Q.ParamByName('updated_at').DataType := ftLargeInt;

        if Snippet.UpdatedAt > 0 then
            Q.ParamByName('updated_at').AsLargeInt := Snippet.UpdatedAt
        else
            Q.ParamByName('updated_at').Clear;

        ExecSQLWithRetry(Q);

        Q.SQL.Text := 'SELECT last_insert_rowid()';
        Q.Open;
        SnippetID := Q.Fields[0].AsInteger;
        Result := SnippetID;
    finally
        Q.Free;
    end;
end;

function TSnippetRepository.SearchByMaskFTS(const Mask: string; UserID: Integer = 0): TArray<TSnippetDTO>;
var
    SafeMask, SQL: string;
begin
    SafeMask := SanitizeFTS5(Mask);
    if SafeMask = '' then
        Exit(nil);

    // Оборачиваем запрос в двойные кавычки для поиска точной фразы
    // и добавляем звездочку для префиксного поиска (чтобы искал даже по части слова)
    SafeMask := '"' + SafeMask + '" *';

    // Выбираем только стандартные поля, чтобы InternalLoadSnippets смог их распарсить
    SQL := 'SELECT ' + SQL_SNIPPET_COLS_S + ' ' +
           'FROM snippets s ' +
           'JOIN snippet_fts fts ON s.id = fts.rowid ' +
           'WHERE snippet_fts MATCH ? ';

    if UserID > 0 then
    begin
        // Сортировать по fts.rank можно, даже если его нет в блоке SELECT
        SQL := SQL + ' AND s.user_id = ? ORDER BY fts.rank ASC';

        // Используем позиционные параметры (знаки вопроса) - это 100% защита от багов FireDAC
        Result := InternalLoadSnippets(SQL, [SafeMask, UserID]);
    end
    else
    begin
        SQL := SQL + ' ORDER BY fts.rank ASC';
        Result := InternalLoadSnippets(SQL, [SafeMask]);
    end;
end;

function TSnippetRepository.SearchByMaskSimple(const Mask: string; UserID: Integer = 0): TArray<TSnippetDTO>;
var
    SearchStr, SQL: string;
begin
    if Trim(Mask) = '' then
        Exit(nil);

    SearchStr := '%' + EscapeLike(Trim(Mask)) + '%';

    SQL := 'SELECT ' + SQL_SNIPPET_COLS + ' ' +
           'FROM snippets ' +
           'WHERE (title LIKE ? COLLATE NOCASE ESCAPE ''\'' OR content LIKE ? COLLATE NOCASE ESCAPE ''\'' ' +
           'OR EXISTS (SELECT 1 FROM snippet_tags st JOIN tags t ON t.id = st.tag_id ' +
           'WHERE st.snippet_id = snippets.id AND t.name LIKE ? COLLATE NOCASE ESCAPE ''\'')) ';

    if UserID > 0 then
    begin
        SQL := SQL + ' AND user_id = ? ORDER BY updated_at DESC, title ASC';
        // Передаем SearchStr трижды: для title, content и имени тега, четвертым идет UserID
        Result := InternalLoadSnippets(SQL, [SearchStr, SearchStr, SearchStr, UserID]);
    end
    else
    begin
        SQL := SQL + ' ORDER BY updated_at DESC, title ASC';
        Result := InternalLoadSnippets(SQL, [SearchStr, SearchStr, SearchStr]);
    end;
end;

function TSnippetRepository.SearchAdvanced(const Query: TStructuredQuery; UseFTS: Boolean; UserID: Integer): TArray<TSnippetDTO>;
var
    Sb: TStringBuilder;
    Params: TList<Variant>;
    FTSInclude, Safe, Word, Phrase, Col: string;
    DF: TQueryDateFilter;
    NF: TQueryNumberFilter;
    NeedStatsJoin: Boolean;
    I: Integer;
begin
    Result := nil;

    NeedStatsJoin := Length(Query.NumberFilters) > 0;
    for DF in Query.DateFilters do
        if DF.Field = qdfLastRun then
            NeedStatsJoin := True;

    FTSInclude := '';
    if UseFTS and (Length(Query.BareWords) > 0) then
    begin
        FTSInclude := SanitizeFTS5(string.Join(' ', Query.BareWords));
        if FTSInclude = '' then
            Exit(nil);
        FTSInclude := '"' + FTSInclude + '" *';
    end;

    Sb := TStringBuilder.Create;
    Params := TList<Variant>.Create;
    try
        Sb.Append('SELECT ' + SQL_SNIPPET_COLS_S + ' ');
        Sb.Append('FROM snippets s ');

        if FTSInclude <> '' then
            Sb.Append('JOIN snippet_fts fts ON fts.rowid = s.id ');

        // LEFT JOIN: сниппеты без записи в snippet_stats должны участвовать
        // в поиске (exec_count = 0, last_run = 0)
        if NeedStatsJoin then
            Sb.Append('LEFT JOIN snippet_stats st ON st.snippet_id = s.id ');

        Sb.Append('WHERE 1 = 1 ');

        if UserID > 0 then
        begin
            Sb.Append('AND s.user_id = ? ');
            Params.Add(UserID);
        end;

        if Query.OnlyFavorites then
        begin
            Sb.Append('AND EXISTS (SELECT 1 FROM snippet_favorites f WHERE f.snippet_id = s.id ');
            if UserID > 0 then
                Sb.Append('AND f.user_id = ? ');
            Sb.Append(') ');
            if UserID > 0 then
                Params.Add(UserID);
        end;

        if Query.ExcludeFavorites then
        begin
            Sb.Append('AND NOT EXISTS (SELECT 1 FROM snippet_favorites f WHERE f.snippet_id = s.id ');
            if UserID > 0 then
                Sb.Append('AND f.user_id = ? ');
            Sb.Append(') ');
            if UserID > 0 then
                Params.Add(UserID);
        end;

        if FTSInclude <> '' then
        begin
            Sb.Append('AND snippet_fts MATCH ? ');
            Params.Add(FTSInclude);
        end;

        for Word in Query.ExcludedWords do
        begin
            if UseFTS then
            begin
                Safe := SanitizeFTS5(Word);
                if Safe = '' then
                    Continue;
                Sb.Append('AND s.id NOT IN (SELECT rowid FROM snippet_fts WHERE snippet_fts MATCH ?) ');
                Params.Add('"' + Safe + '" *');
            end
            else
            begin
                Sb.Append('AND NOT (s.title LIKE ? COLLATE NOCASE ESCAPE ''\'' OR s.content LIKE ? COLLATE NOCASE ESCAPE ''\'' ' +
                    'OR EXISTS (SELECT 1 FROM snippet_tags st JOIN tags t ON t.id = st.tag_id ' +
                    'WHERE st.snippet_id = s.id AND t.name LIKE ? COLLATE NOCASE ESCAPE ''\'')) ');
                Params.Add('%' + EscapeLike(Word) + '%');
                Params.Add('%' + EscapeLike(Word) + '%');
                Params.Add('%' + EscapeLike(Word) + '%');
            end;
        end;

        for Phrase in Query.ExcludedPhrases do
        begin
            if UseFTS then
            begin
                Safe := SanitizeFTS5(Phrase);
                if Safe = '' then
                    Continue;
                Sb.Append('AND s.id NOT IN (SELECT rowid FROM snippet_fts WHERE snippet_fts MATCH ?) ');
                Params.Add('"' + Safe + '"');
            end
            else
            begin
                Sb.Append('AND NOT (s.title LIKE ? COLLATE NOCASE ESCAPE ''\'' OR s.content LIKE ? COLLATE NOCASE ESCAPE ''\'' ' +
                    'OR EXISTS (SELECT 1 FROM snippet_tags st JOIN tags t ON t.id = st.tag_id ' +
                    'WHERE st.snippet_id = s.id AND t.name LIKE ? COLLATE NOCASE ESCAPE ''\'')) ');
                Params.Add('%' + EscapeLike(Phrase) + '%');
                Params.Add('%' + EscapeLike(Phrase) + '%');
                Params.Add('%' + EscapeLike(Phrase) + '%');
            end;
        end;

        for Word in Query.TagValues do
        begin
            Sb.Append('AND EXISTS (SELECT 1 FROM snippet_tags st JOIN tags t ON t.id = st.tag_id ' +
                'WHERE st.snippet_id = s.id AND t.name LIKE ? COLLATE NOCASE ESCAPE ''\'') ');
            Params.Add('%' + EscapeLike(Word) + '%');
        end;

        if Length(Query.CategoryValues) > 0 then
        begin
            // UNION (не UNION ALL) обрывает возможные циклы parent_id
            Sb.Append('AND EXISTS (WITH RECURSIVE category_tree(id) AS (SELECT id FROM snippet_categories WHERE (name LIKE ? COLLATE NOCASE ESCAPE ''\'') ');
            Params.Add('%' + EscapeLike(Query.CategoryValues[0]) + '%');
            for I := 1 to High(Query.CategoryValues) do
            begin
                Sb.Append('OR (name LIKE ? COLLATE NOCASE ESCAPE ''\'') ');
                Params.Add('%' + EscapeLike(Query.CategoryValues[I]) + '%');
            end;
            Sb.Append('UNION SELECT c.id FROM snippet_categories c JOIN category_tree t ON c.parent_id = t.id) ');
            Sb.Append('SELECT 1 FROM category_tree WHERE id = s.category_id) ');
        end;

        if Length(Query.HostValues) > 0 then
        begin
            Sb.Append('AND EXISTS (SELECT 1 FROM snippet_hosts sh JOIN hosts h ON h.id = sh.host_id ' +
                'WHERE sh.snippet_id = s.id AND h.user_id = s.user_id AND (');
            for I := 0 to High(Query.HostValues) do
            begin
                if I > 0 then
                    Sb.Append(' OR ');
                Sb.Append('(h.name LIKE ? ESCAPE ''\'' OR h.hostname LIKE ? ESCAPE ''\'')');
                Safe := '%' + EscapeLike(Query.HostValues[I]) + '%';
                Params.Add(Safe);
                Params.Add(Safe);
            end;
            Sb.Append(')) ');
        end;

        // Язык у сниппета один, поэтому несколько lang: объединяются через OR
        if Length(Query.LanguageValues) > 0 then
        begin
            Sb.Append('AND (s.language LIKE ? COLLATE NOCASE ESCAPE ''\'' ');
            Params.Add('%' + EscapeLike(Query.LanguageValues[0]) + '%');
            for I := 1 to High(Query.LanguageValues) do
            begin
                Sb.Append('OR s.language LIKE ? COLLATE NOCASE ESCAPE ''\'' ');
                Params.Add('%' + EscapeLike(Query.LanguageValues[I]) + '%');
            end;
            Sb.Append(') ');
        end;

        for Word in Query.TitleValues do
        begin
            Sb.Append('AND s.title LIKE ? COLLATE NOCASE ESCAPE ''\'' ');
            Params.Add('%' + EscapeLike(Word) + '%');
        end;

        for Phrase in Query.TitlePhrases do
        begin
            Sb.Append('AND s.title LIKE ? COLLATE NOCASE ESCAPE ''\'' ');
            Params.Add('%' + EscapeLike(Phrase) + '%');
        end;

        for Word in Query.CommentValues do
        begin
            Sb.Append('AND s.comment LIKE ? COLLATE NOCASE ESCAPE ''\'' ');
            Params.Add('%' + EscapeLike(Word) + '%');
        end;

        for Phrase in Query.CommentPhrases do
        begin
            Sb.Append('AND s.comment LIKE ? COLLATE NOCASE ESCAPE ''\'' ');
            Params.Add('%' + EscapeLike(Phrase) + '%');
        end;

        for Word in Query.ContentValues do
        begin
            Sb.Append('AND s.content LIKE ? COLLATE NOCASE ESCAPE ''\'' ');
            Params.Add('%' + EscapeLike(Word) + '%');
        end;

        for Phrase in Query.ContentPhrases do
        begin
            Sb.Append('AND s.content LIKE ? COLLATE NOCASE ESCAPE ''\'' ');
            Params.Add('%' + EscapeLike(Phrase) + '%');
        end;

        if (not UseFTS) and (Length(Query.BareWords) > 0) then
            for Word in Query.BareWords do
            begin
                Sb.Append('AND (s.title LIKE ? COLLATE NOCASE ESCAPE ''\'' OR s.content LIKE ? COLLATE NOCASE ESCAPE ''\'' ' +
                    'OR EXISTS (SELECT 1 FROM snippet_tags st JOIN tags t ON t.id = st.tag_id ' +
                    'WHERE st.snippet_id = s.id AND t.name LIKE ? COLLATE NOCASE ESCAPE ''\'')) ');
                Params.Add('%' + EscapeLike(Word) + '%');
                Params.Add('%' + EscapeLike(Word) + '%');
                Params.Add('%' + EscapeLike(Word) + '%');
            end;

        for Phrase in Query.BarePhrases do
        begin
            if UseFTS then
            begin
                Safe := SanitizeFTS5(Phrase);
                if Safe = '' then
                    Continue;
                Sb.Append('AND s.id IN (SELECT rowid FROM snippet_fts WHERE snippet_fts MATCH ?) ');
                Params.Add('"' + Safe + '"');
            end
            else
            begin
                Sb.Append('AND (s.title LIKE ? COLLATE NOCASE ESCAPE ''\'' OR s.content LIKE ? COLLATE NOCASE ESCAPE ''\'' ' +
                    'OR EXISTS (SELECT 1 FROM snippet_tags st JOIN tags t ON t.id = st.tag_id ' +
                    'WHERE st.snippet_id = s.id AND t.name LIKE ? COLLATE NOCASE ESCAPE ''\'')) ');
                Params.Add('%' + EscapeLike(Phrase) + '%');
                Params.Add('%' + EscapeLike(Phrase) + '%');
                Params.Add('%' + EscapeLike(Phrase) + '%');
            end;
        end;

        for DF in Query.DateFilters do
        begin
            if DF.Field = qdfCreated then
                Col := 's.created_at'
            else if DF.Field = qdfUpdated then
                Col := 's.updated_at'
            else
                Col := 'COALESCE(st.last_exec_at, 0)';
            // Границы: EpochFrom включительно, EpochTo исключительно;
            // оператор относится к окну даты с учётом его точности
            case DF.Op of
                qdoEqual:
                    begin
                        Sb.Append('AND ' + Col + ' >= ? AND ' + Col + ' < ? ');
                        Params.Add(DF.EpochFrom);
                        Params.Add(DF.EpochTo);
                    end;
                qdoGreater:
                    begin
                        Sb.Append('AND ' + Col + ' >= ? ');
                        Params.Add(DF.EpochTo);
                    end;
                qdoGreaterEqual:
                    begin
                        Sb.Append('AND ' + Col + ' >= ? ');
                        Params.Add(DF.EpochFrom);
                    end;
                qdoLess:
                    begin
                        Sb.Append('AND ' + Col + ' < ? ');
                        Params.Add(DF.EpochFrom);
                    end;
                qdoLessEqual:
                    begin
                        Sb.Append('AND ' + Col + ' < ? ');
                        Params.Add(DF.EpochTo);
                    end;
            end;
        end;

        for NF in Query.NumberFilters do
            case NF.Op of
                qdoEqual:
                    begin
                        Sb.Append('AND COALESCE(st.exec_count, 0) = ? ');
                        Params.Add(NF.Value);
                    end;
                qdoGreater:
                    begin
                        Sb.Append('AND COALESCE(st.exec_count, 0) > ? ');
                        Params.Add(NF.Value);
                    end;
                qdoGreaterEqual:
                    begin
                        Sb.Append('AND COALESCE(st.exec_count, 0) >= ? ');
                        Params.Add(NF.Value);
                    end;
                qdoLess:
                    begin
                        Sb.Append('AND COALESCE(st.exec_count, 0) < ? ');
                        Params.Add(NF.Value);
                    end;
                qdoLessEqual:
                    begin
                        Sb.Append('AND COALESCE(st.exec_count, 0) <= ? ');
                        Params.Add(NF.Value);
                    end;
            end;

        if FTSInclude <> '' then
            Sb.Append('ORDER BY fts.rank ASC')
        else
            Sb.Append('ORDER BY s.updated_at DESC, s.title ASC');

        Result := InternalLoadSnippets(Sb.ToString, Params.ToArray);
    finally
        Params.Free;
        Sb.Free;
    end;
end;

procedure TSnippetRepository.RecordRun(SnippetID: Integer; UserID: Integer);
begin
    // UserID <= 0 - пользователь не определён (запуск через глобальный хоткей).
    // executed_by_user_id nullable (ON DELETE SET NULL): отдельный SQL с литеральным NULL,
    // т.к. FireDAC не выводит тип параметра из нетипизированного Null (ошибка -335).
    if UserID > 0 then
        ExecuteSQL(SQL_RECORD_RUN, [SnippetID, UserID])
    else
        ExecuteSQL(SQL_RECORD_RUN_NO_USER, [SnippetID]);
end;

function TSnippetRepository.GetSnippetByCategory(const CategoryID, UserID: Integer): TArray<TSnippetDTO>;
begin
    if UserID > 0 then
        Result := InternalLoadSnippets(SQL_SELECT_SNIPPETS_BY_CATEGORY_USER, [CategoryID, UserID])
    else
        Result := InternalLoadSnippets(SQL_SELECT_SNIPPETS_BY_CATEGORY, [CategoryID]);
end;

function TSnippetRepository.GetSnippetCountByCategory(UserID: Integer): TDictionary<Integer, Integer>;
var
    Q: TFDQuery;
begin
    Result := TDictionary<Integer, Integer>.Create;
    Q := CreateQuery;
    try
        if UserID > 0 then
        begin
            Q.SQL.Text := SQL_GET_SNIPPET_BY_CATEGORY_ID_WITH_USER_ID;
            Q.Params[0].AsInteger := UserID;
        end
        else
        begin
            Q.SQL.Text := SQL_GET_SNIPPET_BY_CATEGORY_ID_NO_USER_ID;
        end;
        Q.Open;

        while not Q.Eof do
        begin
            Result.AddOrSetValue(
                Q.FieldByName('category_id').AsInteger,
                Q.FieldByName('cnt').AsInteger
            );
            Q.Next;
        end;
    finally
        Q.Free;
    end;
end;

function TSnippetRepository.GetTopSnippets(UserID, Limit: Integer): TArray<TSnippetDTO>;
begin
    // UserID = 0 - режим «Все пространства»: без фильтра по user_id
    if UserID > 0 then
        Result := InternalLoadSnippets(SQL_GET_TOP_SNIPPETS, [UserID, Limit])
    else
        Result := InternalLoadSnippets(SQL_GET_TOP_SNIPPETS_ALL, [Limit]);
end;

function TSnippetRepository.GetRecentSnippets(UserID, Limit: Integer): TArray<TSnippetDTO>;
begin
    // UserID = 0 - режим «Все пространства»: без фильтра по user_id
    if UserID > 0 then
        Result := InternalLoadSnippets(SQL_GET_RECENT_SNIPPETS, [UserID, Limit])
    else
        Result := InternalLoadSnippets(SQL_GET_RECENT_SNIPPETS_ALL, [Limit]);
end;

function TSnippetRepository.GetFavorites(UserID: Integer): TArray<TSnippetDTO>;
begin
    if UserID > 0 then
        Result := InternalLoadSnippets(SQL_GET_FAVORITES_BY_USER, [UserID])
    else
        Result := InternalLoadSnippets(SQL_GET_FAVORITES_ALL, []);
end;

function TSnippetRepository.GetFavoriteOrder(UserID: Integer): TArray<Integer>;
var
    Q: TFDQuery;
    List: TList<Integer>;
begin
    List := TList<Integer>.Create;
    Q := CreateQuery;
    try
        if UserID > 0 then
        begin
            Q.SQL.Text := SQL_GET_FAVORITE_ORDER;
            Q.Params[0].AsInteger := UserID;
        end
        else
            Q.SQL.Text := SQL_GET_FAVORITE_ORDER_ALL;

        Q.Open;
        while not Q.Eof do
        begin
            List.Add(Q.Fields[0].AsInteger);
            Q.Next;
        end;
        Result := List.ToArray;
    finally
        List.Free;
        Q.Free;
    end;
end;

function TSnippetRepository.IsFavorite(SnippetID, UserID: Integer): Boolean;
begin
    Result := ExecuteSQLScalar(SQL_IS_FAVORITE, [UserID, SnippetID]) > 0;
end;

procedure TSnippetRepository.AddFavorite(SnippetID, UserID: Integer);
begin
    if IsFavorite(SnippetID, UserID) then
        Exit;
    ExecuteSQL(SQL_ADD_FAVORITE, [UserID, SnippetID, UserID]);
end;

procedure TSnippetRepository.RemoveFavorite(SnippetID, UserID: Integer);
begin
    ExecuteSQL(SQL_REMOVE_FAVORITE, [UserID, SnippetID]);
end;

procedure TSnippetRepository.MoveFavorite(SnippetID, UserID, NewPosition: Integer);
var
    Q, QUpd: TFDQuery;
    Order: TList<Integer>;
    // user_id каждой строки для глобального переноса (UserID=0)
    OrderUsers: TList<Integer>;
    MovedUserID: Integer;
    I, OldIndex, Target: Integer;
begin
    Order := TList<Integer>.Create;
    OrderUsers := TList<Integer>.Create;
    Q := CreateQuery;
    QUpd := CreateQuery;
    try
        if UserID > 0 then
        begin
            Q.SQL.Text := SQL_GET_FAVORITE_ORDER;
            Q.Params[0].AsInteger := UserID;
        end
        else
            Q.SQL.Text := SQL_GET_FAVORITE_ORDER_ALL_PAIRS;

        Q.Open;
        while not Q.Eof do
        begin
            Order.Add(Q.Fields[0].AsInteger);
            if UserID <= 0 then
                OrderUsers.Add(Q.Fields[1].AsInteger);
            Q.Next;
        end;
        Q.Close;

        OldIndex := Order.IndexOf(SnippetID);
        if OldIndex < 0 then
            Exit;

        Target := NewPosition;
        if Target < 0 then
            Target := 0;
        if Target > Order.Count - 1 then
            Target := Order.Count - 1;
        if Target = OldIndex then
            Exit;

        Order.Delete(OldIndex);
        if UserID <= 0 then
        begin
            MovedUserID := OrderUsers[OldIndex];
            OrderUsers.Delete(OldIndex);
            OrderUsers.Insert(Target, MovedUserID);
        end;
        Order.Insert(Target, SnippetID);

        FConnection.StartTransaction;
        try
            // Отдельный запрос: смена SQL на уже открывавшемся TFDQuery
            // не пересобирает коллекцию Params, ParamByName не находит
            QUpd.SQL.Text := SQL_UPDATE_FAVORITE_ORDER;
            for I := 0 to Order.Count - 1 do
            begin
                QUpd.ParamByName('ord').AsInteger := I;
                QUpd.ParamByName('sid').AsInteger := Order[I];
                // Перенос в глобальном режиме затрагивает только строки
                // snippet_id конкретного пользователя (PK user_id+snippet_id
                // допускает тот же snippet_id в избранном у двух пространств)
                if UserID > 0 then
                    QUpd.ParamByName('uid').AsInteger := UserID
                else
                    QUpd.ParamByName('uid').AsInteger := OrderUsers[I];
                ExecSQLWithRetry(QUpd);
            end;
            FConnection.Commit;
        except
            FConnection.Rollback;
            raise;
        end;
    finally
        Q.Free;
        QUpd.Free;
        Order.Free;
        OrderUsers.Free;
    end;
end;

function TSnippetRepository.GetLastRunSnippetID(UserID: Integer): Integer;
var
    V: Variant;
begin
    Result := 0;
    if UserID > 0 then
        V := ExecuteSQLScalar(SQL_GET_LAST_RUN, [UserID])
    else
        V := ExecuteSQLScalar(SQL_GET_LAST_RUN_NO_USER, []);

    if (not VarIsNull(V)) and (not VarIsEmpty(V)) then
        Result := Integer(V);
end;

end.
