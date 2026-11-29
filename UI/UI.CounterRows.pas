unit UI.CounterRows;

interface

uses
    Core.Entities.Snippet,
    MacroCounters,
    MacroEngine,
    System.Generics.Collections
    ;

type
    // Готовая строка вкладки Counters: снимок счётчика + шапка сниппета.
    // Отдельный тип без VCL, чтобы маппинг можно было покрыть DUnitX-тестом.
    TCounterRow = record
        SnippetID: Integer;
        Title: string;
        Current: Int64;
        HasSnippet: Boolean;
    end;

function BuildCounterRows(const Entries: TArray<TCounterEntry>;
    Headers: TDictionary<Integer, TSnippetHeaderDTO>): TArray<TCounterRow>;

// Как BuildCounterRows, но пропускает записи, у которых сниппет удалён
// или в его тексте нет макроса COUNTER. Их ID возвращаются в InvalidIDs
// для удаления из хранилища.
function BuildValidCounterRows(const Entries: TArray<TCounterEntry>;
    Headers: TDictionary<Integer, TSnippetHeaderDTO>;
    Contents: TDictionary<Integer, string>;
    out InvalidIDs: TArray<Integer>): TArray<TCounterRow>;

implementation

function BuildCounterRows(const Entries: TArray<TCounterEntry>;
    Headers: TDictionary<Integer, TSnippetHeaderDTO>): TArray<TCounterRow>;
var
    I: Integer;
    Header: TSnippetHeaderDTO;
begin
    SetLength(Result, Length(Entries));
    for I := 0 to High(Entries) do
    begin
        Result[I].SnippetID := Entries[I].SnippetID;
        Result[I].Current := Entries[I].Current;
        Result[I].Title := '';
        Result[I].HasSnippet := False;

        if Headers <> nil then
            Result[I].HasSnippet := Headers.TryGetValue(Entries[I].SnippetID, Header);
        if Result[I].HasSnippet then
            Result[I].Title := Header.Title;
    end;
end;

function BuildValidCounterRows(const Entries: TArray<TCounterEntry>;
    Headers: TDictionary<Integer, TSnippetHeaderDTO>;
    Contents: TDictionary<Integer, string>;
    out InvalidIDs: TArray<Integer>): TArray<TCounterRow>;
var
    I, RowCount, InvalidCount: Integer;
    ID: Integer;
    Header: TSnippetHeaderDTO;
    Content: string;
    Engine: TMacroEngine;
begin
    SetLength(Result, Length(Entries));
    SetLength(InvalidIDs, Length(Entries));
    RowCount := 0;
    InvalidCount := 0;

    Engine := TMacroEngine.Create;
    try
        for I := 0 to High(Entries) do
        begin
            ID := Entries[I].SnippetID;
            if (Headers <> nil) and Headers.TryGetValue(ID, Header) and
                (Contents <> nil) and Contents.TryGetValue(ID, Content) and
                Engine.HasCounter(Content) then
            begin
                Result[RowCount].SnippetID := ID;
                Result[RowCount].Current := Entries[I].Current;
                Result[RowCount].Title := Header.Title;
                Result[RowCount].HasSnippet := True;
                Inc(RowCount);
            end
            else
            begin
                InvalidIDs[InvalidCount] := ID;
                Inc(InvalidCount);
            end;
        end;
    finally
        Engine.Free;
    end;

    SetLength(Result, RowCount);
    SetLength(InvalidIDs, InvalidCount);
end;

end.
