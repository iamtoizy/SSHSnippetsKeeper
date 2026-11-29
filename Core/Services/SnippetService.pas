unit SnippetService;

interface

uses
    Core.Interfaces.Data, Core.Interfaces.Services,
    Core.Entities.Snippet,
    Core.Entities.Tag,
    System.Generics.Collections,
    System.SysUtils
    ;

type
    // Доменные исключения
    ESnippetValidationException = class(Exception);
    EAccessDeniedException = class(Exception);

    TSnippetService = class(TInterfacedObject, ISnippetService)
    private
        const TOP_SNIPPETS_COUNT = 20;
        const RECENT_SNIPPETS_COUNT = 20;
    private
        FSnippetRepo: ISnippetRepository;
        FCategoryRepo: ICategoryRepository;
        FTagRepo: ITagRepository;
        FUserRepo: IUserRepository;
    public
        constructor Create(
            SnippetRepo: ISnippetRepository;
            CategoryRepo: ICategoryRepository;
            TagRepo: ITagRepository;
            UserRepo: IUserRepository
        );

        function CreateSnippet(const Snippet: TSnippetDTO; const TagIDs: TArray<Integer>): Integer;
        procedure UpdateSnippet(const Snippet: TSnippetDTO; const TagIDs: TArray<Integer>);
        procedure DeleteSnippet(const SnippetID: Integer);
        function DuplicateSnippet(SnippetID: Integer): Integer;
        procedure MoveSnippet(SnippetID, NewCategoryID: Integer);

        // Методы для UI
        function GetSnippetByID(SnippetID: Integer): TSnippetDTO;
        function GetSnippetHeadersByIDs(const SnippetIDs: TArray<Integer>): TDictionary<Integer, TSnippetHeaderDTO>;
        function GetSnippetContentsByIDs(const SnippetIDs: TArray<Integer>): TDictionary<Integer, string>;
        function GetAllSnippets(UserID: Integer = 0): TArray<TSnippetDTO>;
        function GetSnippetsByCategory(CategoryID, UserID: Integer): TArray<TSnippetDTO>;
        function GetSnippetsByTag(TagID: Integer): TArray<TSnippetDTO>;
        function GetSnippetsByTags(const TagIDs: TArray<Integer>; MatchAll: Boolean = False): TArray<TSnippetDTO>;
        function GetTopSnippets(UserID: Integer; Count: Integer): TArray<TSnippetDTO>;
        function GetRecentSnippets(UserID: Integer; Count: Integer): TArray<TSnippetDTO>;

        // Обновленный метод поиска с учетом пространства
        function SearchSnippets(const Query: string; UseFTS: Boolean; UserID: Integer = 0): TArray<TSnippetDTO>;

        procedure RecordRun(SnippetID, UserID: Integer);
        function GetLastRunBatch(const SnippetIDs: TArray<Integer>): TDictionary<Integer, Int64>;
        function GetFavorites(UserID: Integer): TArray<TSnippetDTO>;
        function IsFavorite(SnippetID, UserID: Integer): Boolean;
        procedure AddFavorite(SnippetID, UserID: Integer);
        procedure RemoveFavorite(SnippetID, UserID: Integer);
        procedure MoveFavorite(SnippetID, UserID: Integer; Direction: TFavoriteMoveDirection);
        procedure MoveFavoriteToPosition(SnippetID, UserID, NewPosition: Integer);
        function GetLastRunSnippetID(UserID: Integer): Integer;
    end;

implementation

uses
    Common.Helpers,
    Common.Localization,
    Common.QueryLanguage,
    MacroCounters,
    MacroEngine,
    System.DateUtils
    ;

// Счётчик хранится отдельно от сниппета. Если макрос убрали или сниппет
// удалили, запись в appstate.json становится мусором: она попадает во вкладку
// Counters, хотя запустить её уже нельзя. Ошибка хранилища не отменяет
// успешно сохранённую в БД запись - только пишется в лог.
procedure RemoveSnippetCounter(SnippetID: Integer);
begin
    try
        Counters.RemoveIDs([SnippetID]);
    except
        on E: Exception do
            LogException('TSnippetService.RemoveSnippetCounter', E);
    end;
end;

procedure SyncCounterWithContent(SnippetID: Integer; const Content: string);
begin
    try
        if not TextHasCounterMacro(Content) then
            Counters.RemoveIDs([SnippetID]);
    except
        on E: Exception do
            LogException('TSnippetService.SyncCounterWithContent', E);
    end;
end;

{ TSnippetService }

constructor TSnippetService.Create(
    SnippetRepo: ISnippetRepository;
    CategoryRepo: ICategoryRepository;
    TagRepo: ITagRepository;
    UserRepo: IUserRepository
);
begin
    inherited Create;
    FSnippetRepo := SnippetRepo;
    FCategoryRepo := CategoryRepo;
    FTagRepo := TagRepo;
    FUserRepo := UserRepo;
end;

function TSnippetService.CreateSnippet(const Snippet: TSnippetDTO; const TagIDs: TArray<Integer>): Integer;
var
    CatUserID: Integer;
begin
    if Snippet.UserID <= 0 then
        raise ESnippetValidationException.Create(
            TUIStateLoader.GetMessage('User.InvalidIdError')
        );
    if Snippet.CategoryID <= 0 then
        raise ESnippetValidationException.Create(
            TUIStateLoader.GetMessage('Category.InvalidIdError')
        );

    CatUserID := FCategoryRepo.GetUserID(Snippet.CategoryID);
    if CatUserID = -1 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Category.CategoryNotFound')
    );

    if CatUserID <> Snippet.UserID then
        raise EAccessDeniedException.Create(
            TUIStateLoader.GetMessage('Category.AccessDenied')
        );

    // Сниппет и теги - одна транзакция: иначе при сбое во вставке тегов
    // остаётся сниппет вообще без них
    Result := FSnippetRepo.AddWithTags(Snippet, TagIDs);
end;

procedure TSnippetService.UpdateSnippet(const Snippet: TSnippetDTO; const TagIDs: TArray<Integer>);
var
    CatUserID: Integer;
begin
    if Snippet.ID <= 0 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Snippet.InvalidIdError')
    );

    // Молчаливое обновление несуществующего сниппета = потерянные правки:
    // юзер видит "сохранено", а записи в БД нет
    if FSnippetRepo.GetByID(Snippet.ID).ID = 0 then
        raise ESnippetValidationException.Create(
            TUIStateLoader.GetMessage('Snippet.NotFound')
        );

    CatUserID := FCategoryRepo.GetUserID(Snippet.CategoryID);
    if CatUserID <> Snippet.UserID then
        raise EAccessDeniedException.Create(
            TUIStateLoader.GetMessage('Category.AccessDenied')
        );

    FSnippetRepo.UpdateWithTags(Snippet, TagIDs);
    SyncCounterWithContent(Snippet.ID, Snippet.Content);
end;

procedure TSnippetService.MoveSnippet(SnippetID, NewCategoryID: Integer);
var
    Snip: TSnippetDTO;
    CatUserID: Integer;
begin
    if SnippetID <= 0 then
        raise ESnippetValidationException.Create(
            TUIStateLoader.GetMessage('Snippet.InvalidIdError')
        );

    if NewCategoryID <= 0 then
        raise ESnippetValidationException.Create(
            TUIStateLoader.GetMessage('Category.InvalidIdError')
        );

    Snip := FSnippetRepo.GetByID(SnippetID);
    if Snip.ID = 0 then
        raise ESnippetValidationException.Create(
            TUIStateLoader.GetMessage('Snippet.NotFound')
        );

    CatUserID := FCategoryRepo.GetUserID(NewCategoryID);
    if CatUserID = -1 then
        raise ESnippetValidationException.Create(
            TUIStateLoader.GetMessage('Category.CategoryNotFound')
        );

    if CatUserID = Snip.UserID then
    begin
        Snip.CategoryID := NewCategoryID;
        FSnippetRepo.Update(Snip);
    end
    else
        FSnippetRepo.MoveToWorkspace(SnippetID, CatUserID, NewCategoryID);
end;

procedure TSnippetService.DeleteSnippet(const SnippetID: Integer);
begin
    if SnippetID <= 0 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Snippet.InvalidIdError')
    );
    FSnippetRepo.Delete(SnippetID);
    RemoveSnippetCounter(SnippetID);
end;

function TSnippetService.DuplicateSnippet(SnippetID: Integer): Integer;
var
    Src: TSnippetDTO;
    Tags: TArray<TTagDTO>;
    TagIDs: TArray<Integer>;
    NowStamp: Int64;
    I: Integer;
begin
    if SnippetID <= 0 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Snippet.InvalidIdError')
    );

    Src := FSnippetRepo.GetByID(SnippetID);
    if Src.ID = 0 then
        raise ESnippetValidationException.Create(
            TUIStateLoader.GetMessage('Snippet.NotFound')
        );

    // Полная копия: тот же пользователь/категория/теги, новый ID,
    // свежие время создания/изменения и суффикс в заголовке
    Src.ID := 0;
    Src.Title := Format(TUIStateLoader.GetMessage('Snippet.DuplicateTitleSuffix'), [Src.Title]);
    NowStamp := DateTimeToUnix(Now);
    Src.CreatedAt := NowStamp;
    Src.UpdatedAt := NowStamp;

    Tags := FTagRepo.GetSnippetTags(SnippetID);
    SetLength(TagIDs, Length(Tags));
    for I := 0 to High(Tags) do
        TagIDs[I] := Tags[I].ID;

    Result := CreateSnippet(Src, TagIDs);
end;

function TSnippetService.GetSnippetByID(SnippetID: Integer): TSnippetDTO;
begin
    if SnippetID <= 0 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Snippet.InvalidIdError')
    );
    Result := FSnippetRepo.GetById(SnippetID);
end;

function TSnippetService.GetAllSnippets(UserID: Integer = 0): TArray<TSnippetDTO>;
begin
    Result := FSnippetRepo.GetAll(UserID);
end;

function TSnippetService.GetSnippetsByCategory(CategoryID, UserID: Integer): TArray<TSnippetDTO>;
begin
    if CategoryID <= 0 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Category.InvalidIdError')
    );
    Result := FSnippetRepo.GetSnippetByCategory(CategoryID, UserID);
end;

function TSnippetService.GetSnippetsByTag(TagID: Integer): TArray<TSnippetDTO>;
begin
    if TagID <= 0 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Tag.InvalidIdError')
    );
    Result := FSnippetRepo.GetSnippetsByTag(TagID);
end;

function TSnippetService.GetSnippetsByTags(const TagIDs: TArray<Integer>; MatchAll: Boolean): TArray<TSnippetDTO>;
begin
    Result := FSnippetRepo.GetSnippetsByTags(TagIDs, MatchAll);
end;

function TSnippetService.GetTopSnippets(UserID: Integer; Count: Integer): TArray<TSnippetDTO>;
begin
    if Count <= 0 then Count := TOP_SNIPPETS_COUNT;
    Result := FSnippetRepo.GetTopSnippets(UserID, Count);
end;

function TSnippetService.GetRecentSnippets(UserID: Integer; Count: Integer): TArray<TSnippetDTO>;
begin
    if Count <= 0 then Count := RECENT_SNIPPETS_COUNT;
    Result := FSnippetRepo.GetRecentSnippets(UserID, Count);
end;

function TSnippetService.SearchSnippets(const Query: string; UseFTS: Boolean; UserID: Integer = 0): TArray<TSnippetDTO>;
var
    CleanQuery: string;
    Parsed: TStructuredQuery;
begin
    CleanQuery := Trim(Query);
    Result := [];

    if Length(CleanQuery) < 3 then
        Exit(Result);

    Parsed := TQueryLanguageParser.Parse(CleanQuery);
    if Parsed.IsEmpty then
        Exit(Result);

    if Parsed.HasStructuredFilters then
        Result := FSnippetRepo.SearchAdvanced(Parsed, UseFTS, UserID)
    else if UseFTS then
        Result := FSnippetRepo.SearchByMaskFTS(CleanQuery, UserID)
    else
        Result := FSnippetRepo.SearchByMaskSimple(CleanQuery, UserID);
end;

procedure TSnippetService.RecordRun(SnippetID, UserID: Integer);
begin
    FSnippetRepo.RecordRun(SnippetID, UserID);
end;

function TSnippetService.GetSnippetHeadersByIDs(const SnippetIDs: TArray<Integer>): TDictionary<Integer, TSnippetHeaderDTO>;
begin
    Result := FSnippetRepo.GetSnippetHeadersByIDs(SnippetIDs);
end;

function TSnippetService.GetSnippetContentsByIDs(const SnippetIDs: TArray<Integer>): TDictionary<Integer, string>;
begin
    Result := FSnippetRepo.GetSnippetContentsByIDs(SnippetIDs);
end;

function TSnippetService.GetLastRunBatch(const SnippetIDs: TArray<Integer>): TDictionary<Integer, Int64>;
begin
    Result := FSnippetRepo.GetLastRunBatch(SnippetIDs);
end;

function TSnippetService.GetFavorites(UserID: Integer): TArray<TSnippetDTO>;
begin
    Result := FSnippetRepo.GetFavorites(UserID);
end;

function TSnippetService.IsFavorite(SnippetID, UserID: Integer): Boolean;
begin
    Result := FSnippetRepo.IsFavorite(SnippetID, UserID);
end;

procedure TSnippetService.AddFavorite(SnippetID, UserID: Integer);
begin
    if SnippetID <= 0 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Snippet.InvalidIdError')
    );
    FSnippetRepo.AddFavorite(SnippetID, UserID);
end;

procedure TSnippetService.RemoveFavorite(SnippetID, UserID: Integer);
begin
    if SnippetID <= 0 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Snippet.InvalidIdError')
    );
    FSnippetRepo.RemoveFavorite(SnippetID, UserID);
end;

procedure TSnippetService.MoveFavorite(SnippetID, UserID: Integer; Direction: TFavoriteMoveDirection);
var
    Order: TArray<Integer>;
    I, Idx, NewPos: Integer;
begin
    if SnippetID <= 0 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Snippet.InvalidIdError')
    );

    Order := FSnippetRepo.GetFavoriteOrder(UserID);

    Idx := -1;
    for I := 0 to High(Order) do
        if Order[I] = SnippetID then
        begin
            Idx := I;
            Break;
        end;

    if Idx < 0 then
        Exit;

    case Direction of
        fmTop:  NewPos := 0;
        fmUp:   NewPos := Idx - 1;
        fmDown: NewPos := Idx + 1;
        fmEnd:  NewPos := High(Order);
    else
        NewPos := Idx;
    end;

    FSnippetRepo.MoveFavorite(SnippetID, UserID, NewPos);
end;

function TSnippetService.GetLastRunSnippetID(UserID: Integer): Integer;
begin
    Result := FSnippetRepo.GetLastRunSnippetID(UserID);
end;

procedure TSnippetService.MoveFavoriteToPosition(SnippetID, UserID, NewPosition: Integer);
begin
    if SnippetID <= 0 then raise ESnippetValidationException.Create(
        TUIStateLoader.GetMessage('Snippet.InvalidIdError')
    );
    FSnippetRepo.MoveFavorite(SnippetID, UserID, NewPosition);
end;

end.
