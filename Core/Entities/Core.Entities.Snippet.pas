unit Core.Entities.Snippet;

interface

uses
    Core.Entities.Category,
    Core.Entities.Tag
    ;

type
    TSnippetDTO = record
        ID: Integer;
        UserID: Integer;
        Title: string;
        Content: string;
        Comment: string;
        CategoryID: Integer;
        Category: TCategoryDTO;
        CreatedAt: Int64;
        UpdatedAt: Int64;
        Tags: TArray<TTagDTO>;
        IsSecurityCheckIgnored: Boolean;
        Language: string; // 'bash' | 'bat' | 'powershell' | 'xml' | 'json' | 'ini' | 'markdown'
        LanguageLocked: Boolean; // True = язык выбран вручную, автодетект его не меняет
    end;

    // Компактная шапка сниппета для массовых lookup по ID (вкладка Counters,
    // навигация из настроек): без содержимого и комментариев, чтобы не тащить
    // большие строки из БД ради одного заголовка
    TSnippetHeaderDTO = record
        ID: Integer;
        UserID: Integer;
        Title: string;
        CategoryID: Integer;
    end;

    TSnippetVersionDTO = record
        ID: Integer;
        SnippetID: Integer;
        Title: string;
        Content: string;
        Comment: string;
        CategoryID: Integer;
        ChangedAt: Int64;
    end;

implementation

end.

