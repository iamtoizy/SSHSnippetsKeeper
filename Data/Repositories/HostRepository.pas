unit HostRepository;

interface

uses
    FireDAC.Comp.Client,
    WindowMonitor;

const
    HostMetadataRulePrefix = 'snippet-target-metadata:';
    SnippetTargetDialogRule = 'snippet-target-dialog';

type
    THostMetadataConditions = array[0..1] of string;
    TSnippetTargetDraft = record
        Hosts: TArray<Int64>;
        AllowTitle, DenyTitle: string;
        LiteralTitle, ReplaceMetadata: Boolean;
        Metadata: THostMetadataConditions;
        ReplaceTitleRuleSet: Boolean;
        TitleRuleSetID: Int64;
    end;
    TTargetPolicyDetail = record
        HostName, Environment, Condition: string;
        Scope: Integer;
        TitleMatched: Boolean;
        RuleSetName: string;
        MatchedSetAllows, MatchedSetDenies: TArray<string>;
    end;

function PreviewSnippetWindow(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; const Windows: TArray<TWindowMonitorInfo>;
    const Draft: TSnippetTargetDraft; out Reason: string; out Detail: TTargetPolicyDetail): Boolean;

function ParseHostMetadataCondition(const Condition: string; out FieldName, Value: string): Boolean;
function AllowsSnippetTarget(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; out Reason: string;
    AmbiguousWindow: Boolean; out MatchedHostID: Int64): Boolean; overload;
function AllowsSnippetTarget(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; out Reason: string): Boolean; overload;
function AllowsSnippetWindow(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; const Windows: TArray<TWindowMonitorInfo>;
    out Reason: string; out MatchedHostID: Int64): Boolean; overload;
function AllowsSnippetWindow(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; const Windows: TArray<TWindowMonitorInfo>;
    out Reason: string): Boolean; overload;

implementation

uses
    Common.RegexSafety,
    System.StrUtils,
    System.RegularExpressions,
    System.SysUtils;

function ParseHostMetadataCondition(const Condition: string; out FieldName, Value: string): Boolean;
var
    Sep: Integer;
begin
    Sep := Pos('=', Condition);
    FieldName := LowerCase(Trim(Copy(Condition, 1, Sep - 1)));
    Value := Trim(Copy(Condition, Sep + 1, MaxInt));
    Result := (Sep > 0) and (Value <> '') and
        ((FieldName = 'env') or (FieldName = 'name') or (FieldName = 'group'));
end;

function EvaluateTitleRuleSet(Q: TFDQuery; SnippetID, UserID: Integer;
    const Title: string; const Draft: TSnippetTargetDraft; UseDraft: Boolean;
    out Reason: string; var Detail: TTargetPolicyDetail): Boolean;
var
    HasAllow, Matches: Boolean;
    Pattern, RuleName: string;
    Options: TRegExOptions;
begin
    Reason := '';
    Q.Close;
    Q.SQL.Text := 'SELECT s.name, r.effect, r.title_pattern, r.name, r.case_sensitive FROM window_title_rule_sets s ' +
        'LEFT JOIN window_title_set_rules r ON r.set_id = s.id AND r.enabled = 1 ' +
        'WHERE s.user_id = :workspace AND ';
    if UseDraft and Draft.ReplaceTitleRuleSet then
    begin
        if Draft.TitleRuleSetID = 0 then
            Exit(True);
        Q.SQL.Add('s.id = :set_id ORDER BY r.id');
        Q.ParamByName('set_id').AsLargeInt := Draft.TitleRuleSetID;
    end
    else
    begin
        Q.SQL.Add('s.id = (SELECT set_id FROM snippet_window_rule_sets ' +
            'WHERE snippet_id = :snippet AND user_id = :workspace) ORDER BY r.id');
        Q.ParamByName('snippet').AsInteger := SnippetID;
    end;
    Q.ParamByName('workspace').AsInteger := UserID;
    Q.Open;
    if Q.Eof and UseDraft and Draft.ReplaceTitleRuleSet then
    begin
        Reason := 'Terminal.TargetRuleError';
        Exit(False);
    end;
    HasAllow := False;
    while not Q.Eof do
    begin
        Detail.RuleSetName := Q.Fields[0].AsString;
        if not Q.Fields[1].IsNull then
        begin
            Pattern := Q.Fields[2].AsString;
            Options := [];
            if Q.Fields[4].AsInteger = 0 then
                Options := [roIgnoreCase];
            RuleName := Q.Fields[3].AsString;
            if RuleName = '' then
                RuleName := Pattern;
            if not TRegexSafety.TryMatch(Title, Pattern, Options, Matches) then
            begin
                Reason := 'Terminal.TargetRuleError';
                Exit(False);
            end;
            Matches := Matches and (Title <> '');
            if Q.Fields[1].AsString = 'allow' then
            begin
                HasAllow := True;
                if Matches then
                    Detail.MatchedSetAllows := Detail.MatchedSetAllows + [RuleName];
            end
            else if Matches then
                Detail.MatchedSetDenies := Detail.MatchedSetDenies + [RuleName];
        end;
        Q.Next;
    end;
    if Length(Detail.MatchedSetDenies) > 0 then
        Reason := 'Terminal.TargetSetDenied'
    else if HasAllow and (Length(Detail.MatchedSetAllows) = 0) then
        Reason := 'Terminal.TargetSetNoAllow';
    Result := Reason = '';
end;

function EvaluateSnippetTarget(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; out Reason: string; AmbiguousWindow: Boolean;
    const Draft: TSnippetTargetDraft; UseDraft: Boolean; out MatchedHostID: Int64;
    out Detail: TTargetPolicyDetail): Boolean;
var
    Q: TFDQuery;
    HostID, Candidate: Int64;
    Linked, HasMetadata: Boolean;
    HasAllow, MatchedAllow: array[0..2] of Boolean;
    Matches, TitleMatches: Boolean;
    Scope: Integer;
    Pattern, Mode, Effect, Exe, WinClass, Title: string;
    Options: TRegExOptions;
    StartPos, Offset: Integer;
    Found: Boolean;
    Metadata, FieldName, Value, HostName, HostEnv, MetadataAllow: string;
    Groups: TArray<string>;

    function IsHostChar(C: Char): Boolean;
    begin
        Result := CharInSet(C, ['a'..'z', '0'..'9', '.', '_', '-', ':']);
    end;

    function HasHostToken(const Value: string): Boolean;
    var
        Token: string;
        Last: Integer;
    begin
        Token := LowerCase(Trim(Value));
        Result := False;
        if Token = '' then
            Exit;
        StartPos := 1;
        while StartPos <= Length(Title) do
        begin
            Offset := Pos(Token, Title, StartPos);
            if Offset = 0 then
                Exit;
            Last := Offset + Length(Token);
            if ((Offset = 1) or not IsHostChar(Title[Offset - 1])) and
                ((Last > Length(Title)) or not IsHostChar(Title[Last])) then
                Exit(True);
            StartPos := Offset + 1;
        end;
    end;

    function RuleMatches(out RuleMatch: Boolean): Boolean;
    var
        Subject, Mask, Ch: string;
        C: Char;
    begin
        Result := True;
        RuleMatch := False;
        Exe := Q.FieldByName('process_exe').AsString;
        WinClass := Q.FieldByName('window_class').AsString;
        if ((Exe <> '') and not SameText(Exe, Window.ExeName)) or
           ((WinClass <> '') and not SameText(WinClass, Window.WindowClass)) then
            Exit;
        Pattern := Q.FieldByName('title_pattern').AsString;
        if Pattern = '' then
        begin
            RuleMatch := (Exe <> '') or (WinClass <> '');
            Exit(RuleMatch);
        end;
        if Window.WindowTitle = '' then
            Exit(False);
        Mode := Q.FieldByName('pattern_mode').AsString;
        Options := [];
        Subject := Window.WindowTitle;
        if Q.FieldByName('case_sensitive').AsInteger = 0 then
            Options := [roIgnoreCase];
        if Mode = 'wildcard' then
        begin
            Mask := '\A';
            for C in Pattern do
            begin
                Ch := C;
                case C of
                    '*': Mask := Mask + '.*';
                    '?': Mask := Mask + '.';
                else
                    Mask := Mask + TRegEx.Escape(Ch);
                end;
            end;
            RuleMatch := False;
            Exit(TRegexSafety.TryMatch(Subject, Mask + '\z', Options, RuleMatch));
        end;
        if Mode = 'regex' then
            Exit(TRegexSafety.TryMatch(Subject, Pattern, Options, RuleMatch));
        if roIgnoreCase in Options then
        begin
            Subject := LowerCase(Subject);
            Pattern := LowerCase(Pattern);
        end;
        if Mode = 'contains' then
            RuleMatch := Pos(Pattern, Subject) > 0
        else if Mode = 'startsWith' then
            RuleMatch := Subject.StartsWith(Pattern)
        else if Mode = 'endsWith' then
            RuleMatch := Subject.EndsWith(Pattern)
        else if Mode = 'exact' then
            RuleMatch := Subject = Pattern
        else
            Result := False;
    end;

    function IsLinkedHost(ID: Int64): Boolean;
    begin
        for var LinkedID in Draft.Hosts do
            if LinkedID = ID then
                Exit(True);
        Result := False;
    end;

begin
    Reason := '';
    Detail := Default(TTargetPolicyDetail);
    MatchedHostID := 0;
    Q := TFDQuery.Create(nil);
    try
        Q.Connection := Connection;
        Q.SQL.Text := 'SELECT EXISTS(SELECT 1 FROM snippet_hosts WHERE snippet_id = :snippet)';
        Q.ParamByName('snippet').AsInteger := SnippetID;
        Q.Open;
        Linked := Q.Fields[0].AsInteger <> 0;
        Q.Close;
        HostID := 0;
        Q.SQL.Text := 'SELECT EXISTS(SELECT 1 FROM snippet_window_rules WHERE snippet_id = :snippet ' +
            'AND enabled = 1 AND notes LIKE ''snippet-target-metadata:%'')';
        Q.ParamByName('snippet').AsInteger := SnippetID;
        Q.Open;
        HasMetadata := Q.Fields[0].AsInteger <> 0;
        Q.Close;
        if UseDraft then
        begin
            Linked := Length(Draft.Hosts) > 0;
            if Draft.ReplaceMetadata then
                HasMetadata := (Draft.Metadata[0] <> '') or (Draft.Metadata[1] <> '');
        end;
        if UseDraft and (Draft.AllowTitle <> '') and (Window.WindowTitle <> '') then
        begin
            if Draft.LiteralTitle then
                Detail.TitleMatched := ContainsText(Window.WindowTitle, Draft.AllowTitle)
            else
                Detail.TitleMatched := TRegexSafety.IsMatch(Window.WindowTitle, Draft.AllowTitle, [roIgnoreCase]);
        end;
        if Linked or HasMetadata then
        begin
            if AmbiguousWindow then
            begin
                Reason := 'Terminal.TargetAmbiguous';
                Exit(False);
            end;
            Title := LowerCase(Window.WindowTitle);
            Q.SQL.Text := 'SELECT h.id, h.name, h.hostname, h.env, ' +
                'EXISTS(SELECT 1 FROM snippet_hosts sh WHERE sh.host_id = h.id AND sh.snippet_id = :snippet) AS linked ' +
                'FROM hosts h WHERE h.user_id = :user_id';
            Q.ParamByName('snippet').AsInteger := SnippetID;
            Q.ParamByName('user_id').AsInteger := UserID;
            Q.Open;
            Found := False;
            while not Q.Eof do
            begin
                Candidate := Q.FieldByName('id').AsLargeInt;
                TitleMatches := HasHostToken(Q.FieldByName('name').AsString) or
                    HasHostToken(Q.FieldByName('hostname').AsString);
                if TitleMatches then
                begin
                    if HostID <> 0 then
                    begin
                        Reason := 'Terminal.TargetAmbiguous';
                        Exit(False);
                    end;
                    HostID := Candidate;
                    if UseDraft then
                        Found := not Linked or IsLinkedHost(Candidate)
                    else
                        Found := not Linked or (Q.FieldByName('linked').AsInteger <> 0);
                    HostName := Q.FieldByName('name').AsString;
                    HostEnv := Q.FieldByName('env').AsString;
                end;
                Q.Next;
            end;
            Q.Close;
            if not Found then
            begin
                if HostID = 0 then
                    Reason := 'Terminal.TargetUnknown'
                else
                begin
                    Detail.HostName := HostName;
                    Detail.Environment := HostEnv;
                    Reason := 'Terminal.TargetHostNotSelected';
                end;
                Exit(False);
            end;
        end;
        MatchedHostID := HostID;
        Detail.HostName := HostName;
        Detail.Environment := HostEnv;
        if HasMetadata then
        begin
            Q.SQL.Text := 'SELECT g.name FROM host_group_links l JOIN host_groups g ON g.id = l.group_id ' +
                'WHERE l.host_id = :host AND g.user_id = :workspace';
            Q.ParamByName('host').AsLargeInt := HostID;
            Q.ParamByName('workspace').AsInteger := UserID;
            Q.Open;
            while not Q.Eof do
            begin
                Groups := Groups + [Q.Fields[0].AsString];
                Q.Next;
            end;
            Q.Close;
        end;
        Q.SQL.Text := 'SELECT 0 AS scope, id, effect, pattern_mode, title_pattern, window_class, process_exe, case_sensitive, priority, '''' AS notes ' +
            'FROM host_window_rules WHERE host_id = :host AND enabled = 1 UNION ALL ' +
            'SELECT 1, id, effect, pattern_mode, title_pattern, window_class, process_exe, case_sensitive, priority, notes ' +
            'FROM snippet_window_rules WHERE snippet_id = :snippet AND enabled = 1 ';
        if UseDraft then
        begin
            Q.SQL.Add('AND COALESCE(notes, '''') <> :dialog');
            if Draft.ReplaceMetadata then
                Q.SQL.Add('AND COALESCE(notes, '''') NOT LIKE :metadata');
            Q.SQL.Add('UNION ALL SELECT 1, 0, ''allow'', :allow_mode, :allow_title, '''', '''', 0, 0, '''' WHERE :allow_title <> ''''');
            Q.SQL.Add('UNION ALL SELECT 1, 0, ''deny'', ''regex'', :deny_title, '''', '''', 0, 0, '''' WHERE :deny_title <> ''''');
            if Draft.ReplaceMetadata then
            begin
                Q.SQL.Add('UNION ALL SELECT 1, 0, ''allow'', ''regex'', '''', '''', '''', 0, 0, :allow_meta WHERE :allow_meta <> ''''');
                Q.SQL.Add('UNION ALL SELECT 1, 0, ''deny'', ''regex'', '''', '''', '''', 0, 0, :deny_meta WHERE :deny_meta <> ''''');
            end;
        end;
        Q.SQL.Add('ORDER BY scope, priority DESC, id');
        Q.ParamByName('host').AsLargeInt := HostID;
        Q.ParamByName('snippet').AsInteger := SnippetID;
        if UseDraft then
        begin
            Q.ParamByName('dialog').AsString := SnippetTargetDialogRule;
            if Draft.LiteralTitle then
                Q.ParamByName('allow_mode').AsString := 'contains'
            else
                Q.ParamByName('allow_mode').AsString := 'regex';
            Q.ParamByName('allow_title').AsString := Draft.AllowTitle;
            Q.ParamByName('deny_title').AsString := Draft.DenyTitle;
            if Draft.ReplaceMetadata then
            begin
                Q.ParamByName('metadata').AsString := HostMetadataRulePrefix + '%';
                Q.ParamByName('allow_meta').AsString := '';
                Q.ParamByName('deny_meta').AsString := '';
                if Draft.Metadata[0] <> '' then
                    Q.ParamByName('allow_meta').AsString := HostMetadataRulePrefix + Draft.Metadata[0];
                if Draft.Metadata[1] <> '' then
                    Q.ParamByName('deny_meta').AsString := HostMetadataRulePrefix + Draft.Metadata[1];
            end;
        end;
        Q.Open;
        for Scope := Low(HasAllow) to High(HasAllow) do
        begin
            HasAllow[Scope] := False;
            MatchedAllow[Scope] := False;
        end;
        while not Q.Eof do
        begin
            Effect := Q.FieldByName('effect').AsString;
            Scope := Q.FieldByName('scope').AsInteger;
            Metadata := Q.FieldByName('notes').AsString;
            if Metadata.StartsWith(HostMetadataRulePrefix, True) then
            begin
                Scope := 2;
                if not ParseHostMetadataCondition(Copy(Metadata, Length(HostMetadataRulePrefix) + 1, MaxInt), FieldName, Value) then
                begin
                    Reason := 'Terminal.TargetRuleError';
                    Exit(False);
                end;
                Matches := False;
                if FieldName = 'env' then
                    Matches := SameText(HostEnv, Value)
                else if FieldName = 'name' then
                    Matches := SameText(HostName, Value)
                else
                    for var GroupName in Groups do
                        if SameText(GroupName, Value) then
                        begin
                            Matches := True;
                            Break;
                        end;
            end
            else if not RuleMatches(Matches) then
            begin
                Reason := 'Terminal.TargetRuleError';
                Exit(False);
            end;
            if Effect = 'deny' then
            begin
                if Matches then
                begin
                    Reason := 'Terminal.TargetDenied';
                    Detail.Scope := Scope;
                    if Scope = 2 then
                        Detail.Condition := FieldName + '=' + Value;
                    Exit(False);
                end;
            end
            else
            begin
                HasAllow[Scope] := True;
                MatchedAllow[Scope] := MatchedAllow[Scope] or Matches;
                if Scope = 2 then
                    MetadataAllow := FieldName + '=' + Value;
            end;
            Q.Next;
        end;
        Result := (not HasAllow[0] or MatchedAllow[0]) and
            (not HasAllow[1] or MatchedAllow[1]) and (not HasAllow[2] or MatchedAllow[2]);
        if not Result then
        begin
            Reason := 'Terminal.TargetNoAllow';
            for Scope := Low(HasAllow) to High(HasAllow) do
                if HasAllow[Scope] and not MatchedAllow[Scope] then
                begin
                    Detail.Scope := Scope;
                    if Scope = 2 then
                        Detail.Condition := MetadataAllow;
                    Break;
                end;
        end
        else
            Result := EvaluateTitleRuleSet(Q, SnippetID, UserID, Window.WindowTitle,
                Draft, UseDraft, Reason, Detail);
    finally
        Q.Free;
    end;
end;

function IsAmbiguousWindow(const Window: TWindowMonitorInfo;
    const Windows: TArray<TWindowMonitorInfo>): Boolean;
begin
    for var Other in Windows do
        if (Other.HWND <> Window.HWND) and SameText(Other.WindowTitle, Window.WindowTitle) and
            SameText(Other.WindowClass, Window.WindowClass) and SameText(Other.ExeName, Window.ExeName) then
            Exit(True);
    Result := False;
end;

function PreviewSnippetWindow(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; const Windows: TArray<TWindowMonitorInfo>;
    const Draft: TSnippetTargetDraft; out Reason: string; out Detail: TTargetPolicyDetail): Boolean;
var
    HostID: Int64;
begin
    Result := EvaluateSnippetTarget(Connection, SnippetID, UserID, Window, Reason,
        IsAmbiguousWindow(Window, Windows), Draft, True, HostID, Detail);
end;

function AllowsSnippetTarget(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; out Reason: string;
    AmbiguousWindow: Boolean; out MatchedHostID: Int64): Boolean;
var
    Detail: TTargetPolicyDetail;
begin
    Result := EvaluateSnippetTarget(Connection, SnippetID, UserID, Window, Reason,
        AmbiguousWindow, Default(TSnippetTargetDraft), False, MatchedHostID, Detail);
end;

function AllowsSnippetWindow(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; const Windows: TArray<TWindowMonitorInfo>;
    out Reason: string; out MatchedHostID: Int64): Boolean;
begin
    Result := AllowsSnippetTarget(Connection, SnippetID, UserID, Window, Reason,
        IsAmbiguousWindow(Window, Windows), MatchedHostID);
end;

function AllowsSnippetTarget(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; out Reason: string): Boolean;
var
    IgnoredHostID: Int64;
begin
    Result := AllowsSnippetTarget(Connection, SnippetID, UserID, Window, Reason,
        False, IgnoredHostID);
end;

function AllowsSnippetWindow(Connection: TFDConnection; SnippetID, UserID: Integer;
    const Window: TWindowMonitorInfo; const Windows: TArray<TWindowMonitorInfo>;
    out Reason: string): Boolean;
var
    IgnoredHostID: Int64;
begin
    Result := AllowsSnippetWindow(Connection, SnippetID, UserID, Window, Windows,
        Reason, IgnoredHostID);
end;

end.
