unit Core.Interfaces.Data;

interface

uses
    Common.QueryLanguage,
    Core.Entities.Category,
    Core.Entities.Chain,
    Core.Entities.RunAudit,
    Core.Entities.SavedQuery,
    Core.Entities.Snippet,
    Core.Entities.Tag,
    Core.Entities.User,
    System.Generics.Collections
    ;

type
    IDatabaseManager = interface
        ['{819F7354-9343-4C93-9F93-72782A021008}']
        procedure OpenDatabase(const Filename: string);
        // WithSeedData=False - чистая схема без демо-набора (пространств,
        // сниппетов, поисков и цепочек)
        procedure CreateDatabase(const Filename: string; WithSeedData: Boolean = True);
        procedure CloseDatabase;
        function IsConnected: Boolean;
        function GetConnectionString: string;
        // Полный путь к файлу открытой БД; '' если не подключены или :memory:
        function DatabaseFile: string;
        // Снапшот файла БД перед массовым импортом markdown (pre_import_*.bak).
        // Возвращает путь к копии или '' (in-memory, файл БД отсутствует)
        function CreateImportSnapshot: string;
    end;

    // Репозитории
    ISnippetRepository = interface
        ['{DD06967A-A691-4AE5-B0E0-44595ABC6A34}']
        function Add(const Snippet: TSnippetDTO): Integer;
        procedure Update(const Snippet: TSnippetDTO);
        procedure Delete(SnippetID: Integer);
        procedure UpdateTags(SnippetID: Integer; const TagIDs: TArray<Integer>);
        // Сниппет и его теги пишутся одной транзакцией: при сбое не остаётся
        // ни новой строки без тегов, ни сниппета с потерянными связями
        function AddWithTags(const Snippet: TSnippetDTO; const TagIDs: TArray<Integer>): Integer;
        procedure UpdateWithTags(const Snippet: TSnippetDTO; const TagIDs: TArray<Integer>);
        // Перенос сниппета в другое пространство: user_id + category_id + миграция избранного
        procedure MoveToWorkspace(SnippetID, NewUserID, NewCategoryID: Integer);
        function GetById(SnippetID: Integer): TSnippetDTO;
        // Шапки сниппетов пачкой по ID: заголовок/категория/владелец без содержимого
        function GetSnippetHeadersByIDs(const SnippetIDs: TArray<Integer>): TDictionary<Integer, TSnippetHeaderDTO>;
        // Содержимое пачкой по ID: нужно для проверки наличия макроса COUNTER
        function GetSnippetContentsByIDs(const SnippetIDs: TArray<Integer>): TDictionary<Integer, string>;
        function GetAll(UserID: Integer = 0): TArray<TSnippetDTO>;
        function GetSnippetByCategory(const CategoryID, UserID: Integer): TArray<TSnippetDTO>;
        function GetSnippetsByTag(const TagID: Integer): TArray<TSnippetDTO>;
        function GetSnippetsByTags(const TagIDs: TArray<Integer>; MatchAll: Boolean = False): TArray<TSnippetDTO>;
        function GetTopSnippets(UserID: Integer; Count: Integer): TArray<TSnippetDTO>;
        function GetRecentSnippets(UserID: Integer; Count: Integer): TArray<TSnippetDTO>;
        function SearchByMaskFTS(const Mask: string; UserID: Integer = 0): TArray<TSnippetDTO>;
        function SearchByMaskSimple(const Mask: string; UserID: Integer = 0): TArray<TSnippetDTO>;
        function SearchAdvanced(const Query: TStructuredQuery; UseFTS: Boolean; UserID: Integer = 0): TArray<TSnippetDTO>;
        procedure RecordRun(SnippetID, UserID: Integer);
        // Время последнего запуска по списку ID (snippet_stats.last_exec_at)
        function GetLastRunBatch(const SnippetIDs: TArray<Integer>): TDictionary<Integer, Int64>;
        function GetFavorites(UserID: Integer): TArray<TSnippetDTO>;
        function GetFavoriteOrder(UserID: Integer): TArray<Integer>;
        function IsFavorite(SnippetID, UserID: Integer): Boolean;
        procedure AddFavorite(SnippetID, UserID: Integer);
        procedure RemoveFavorite(SnippetID, UserID: Integer);
        procedure MoveFavorite(SnippetID, UserID, NewPosition: Integer);
        function GetLastRunSnippetID(UserID: Integer): Integer;
    end;

    ISnippetHistoryRepository = interface
        ['{7C1D9E42-5A3B-4F6E-9C08-2D45A1B7E3F9}']
        function GetVersions(SnippetID, Limit: Integer): TArray<TSnippetVersionDTO>;
        function GetVersion(VersionID: Integer): TSnippetVersionDTO;
        function GetVersionCount(SnippetID: Integer): Integer;
        procedure DeleteOldest(SnippetID, KeepCount: Integer);
        procedure SetSuppressed(Suppressed: Boolean);
    end;

    // Журнал аудита запусков. BeginRun пишет строку в момент старта попытки,
    // FinishRun обновляет её финальным статусом; оба шага независимы,
    // чтобы падение приложения не теряло факт запуска.
    IRunAuditRepository = interface
        ['{E2A7C4B1-58D3-4F16-9B62-7C0D5A8E41F7}']
        function BeginRun(const Start: TRunAuditStart): Int64;
        procedure FinishRun(RunID: Int64; const Finish: TRunAuditFinish);
        function Query(const Filter: TRunAuditFilter): TArray<TRunAuditRecord>;
    end;

    ICategoryRepository = interface
        ['{BC294608-2FA0-4AE5-B163-7EA9F05435A8}']
        function GetAll(UserID: Integer = 0): TArray<TCategoryDTO>;
        function GetByID(ID: Integer): TCategoryDTO;
        function GetSnippetsByCategory(const CategoryID: Integer): TArray<TSnippetDTO>;
        procedure MoveCategory(ID, NewParentID, Position: Integer);
        procedure DeleteCategory(ID: Integer);
        function AddCategory(const Name: string; ParentID, UserID: Integer): Integer;
        procedure UpdateName(ID: Integer; const NewName: string);
        function GetUserID(ID: Integer): Integer;
        function ExistsInParent(const Name: string; ParentID, UserID: Integer): Boolean;
    end;

    ITagRepository = interface
        ['{F0C84D2F-4DD9-4863-BD73-AE91BDF65E6F}']
        function Add(const Tag: TTagDTO): Integer;
        procedure Update(const Tag: TTagDTO);
        procedure Delete(ID: Integer);

        function GetByID(ID: Integer): TTagDTO;
        function GetByName(const Name: string): TArray<TTagDTO>;
        function GetAll: TArray<TTagDTO>;

        function GetSnippetTags(SnippetID: Integer): TArray<TTagDTO>;
        procedure DeleteUnusedTags;

        function GetOrCreateTag(const TagName: string): Integer;
        procedure LinkTagToSnippet(SnippetID, TagID: Integer);
        procedure UnlinkTagFromSnippet(SnippetID, TagID: Integer);
        procedure ClearTagsForSnippet(SnippetID: Integer);

        procedure LinkTagsToSnippetBatch(SnippetID: Integer; const TagIDs: TArray<Integer>);
        function ExistsByName(const Name: string; ExcludeTagID: Integer = 0): Boolean;
    end;

    IUserRepository = interface
        ['{D4565779-919A-4287-B0A3-16273737BDC0}']
        function Add(const User: TUserDTO): Integer;
        procedure Update(const User: TUserDTO);
        procedure Delete(Id: Integer);
        function GetByID(Id: Integer): TUserDTO;
        function GetAll: TArray<TUserDTO>;
        function GetByName(const Name: string): TArray<TUserDTO>;
        function TryGetByID(ID: Integer; out User: TUserDTO): Boolean;
    end;

    IChainRepository = interface
        ['{5E2C81F4-9A6D-4B37-A8C1-3D90E47B26F5}']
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

    ISavedQueryRepository = interface
        ['{3F8A21C7-9B4E-4D1A-A7C6-52E90B8D4F17}']
        function GetAll(UserID: Integer = 0): TArray<TSavedQueryDTO>;
        function GetByID(ID: Integer): TSavedQueryDTO;
        function Add(const SavedQuery: TSavedQueryDTO): Integer;
        procedure UpdateName(ID: Integer; const NewName: string);
        procedure UpdateQueryText(ID: Integer; const NewQueryText: string);
        procedure Delete(ID: Integer);
        function NameExists(const Name: string; UserID, ExcludeID: Integer): Boolean;
    end;

implementation

end.
