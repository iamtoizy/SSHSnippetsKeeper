unit Common.TitlePattern;

// Переиспользуемый построитель regex для заголовков окон: редактор
// WindowDenyBuilderUI и будущие правила целевых окон используют один
// и тот же код, поэтому «содержит / начинается / маска» не расходятся

interface

uses
    System.SysUtils
    ;

type
    TTitlePatternMode = (pmContains, pmStartsWith, pmEndsWith, pmExact,
        pmWildcard, pmRegex);

    TTitlePattern = record
    public
        // Литеральные режимы экранируют текст через TRegEx.Escape,
        // маска переводит * и ? в regex-квантификаторы
        class function Build(const AText: string;
            AMode: TTitlePatternMode): string; static;
        class function WildcardToRegex(const AMask: string): string; static;
    end;

implementation

uses
    System.Classes,
    System.RegularExpressions
    ;

class function TTitlePattern.Build(const AText: string;
    AMode: TTitlePatternMode): string;
begin
    case AMode of
        pmContains: Result := '.*' + TRegEx.Escape(AText) + '.*';
        pmStartsWith: Result := '^' + TRegEx.Escape(AText);
        pmEndsWith: Result := TRegEx.Escape(AText) + '$';
        pmExact: Result := '^' + TRegEx.Escape(AText) + '$';
        pmWildcard: Result := WildcardToRegex(AText);
    else
        Result := AText;
    end;
end;

class function TTitlePattern.WildcardToRegex(const AMask: string): string;
var
    SB: TStringBuilder;
    Ch: Char;
begin
    SB := TStringBuilder.Create(Length(AMask) * 2);
    try
        for Ch in AMask do
            case Ch of
                '*': SB.Append('.*');
                '?': SB.Append('.');
            else
                SB.Append(TRegEx.Escape(Ch));
            end;
        Result := SB.ToString;
    finally
        SB.Free;
    end;
end;

end.
