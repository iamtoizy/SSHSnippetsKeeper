unit SnippetTargetsUI;

interface

uses
    Core.Interfaces.App,
    System.Classes,
    Vcl.ComCtrls,
    Vcl.Forms,
    Vcl.StdCtrls;

type
    TSnippetTargetsDialog = class(TForm)
    private
        FContext: IAppContext;
        FUserID, FSnippetID: Integer;
        FTitleRuleSet: TComboBox;
        FEditSetButton, FRenameSetButton: TButton;
        FWindows, FRulesView: TListView;
        FMatchesOnly: TCheckBox;
        FStatus: TLabel;
        procedure RenameSelectedSet(Sender: TObject);
        procedure ShowHelp(Sender: TObject);
        procedure ResizeColumns(Sender: TObject);
        procedure LoadTitleRuleSets(ASelectedID: Int64);
        procedure CreateTitleRuleSet(Sender: TObject);
        procedure EditSelectedSet(Sender: TObject);
        procedure RefreshWindows(Sender: TObject);
        procedure MatchesOnlyClick(Sender: TObject);
        procedure BuildTargetView;
        function HasLegacyRestrictions: Boolean;
        procedure Save(Sender: TObject);
    public
        class procedure ManageTitleRuleSets(Owner: TComponent; const Context: IAppContext); static;
        class procedure Execute(Owner: TComponent; const Context: IAppContext;
            UserID, SnippetID: Integer); static;
    end;

implementation

uses
    Common.AppState,
    Common.Localization,
    Common.RegexSafety,
    CustomHelpFormUI,
    FireDAC.Comp.Client,
    HostRepository,
    System.JSON,
    System.RegularExpressions,
    System.SysUtils,
    System.Types,
    System.UITypes,
    Vcl.Controls,
    Vcl.Dialogs,
    Vcl.ExtCtrls,
    Vcl.Graphics,
    Vcl.ImgList,
    Vcl.Themes,
    WindowDenyBuilderUI,
    WindowMonitor;

const
    MATCHES_ONLY_STATE = 'snippetTargetsMatchesOnly';

type
    TTitleRuleSetManager = class(TForm)
    private
        FContext: IAppContext;
        FWorkspace, FSets: TComboBox;
        function WorkspaceID: Integer;
        function SetID: Int64;
        procedure Reload(Sender: TObject);
        procedure AddSet(Sender: TObject);
        procedure EditSet(Sender: TObject);
        procedure RenameSet(Sender: TObject);
        procedure DeleteSet(Sender: TObject);
    end;

function SelectedID(Combo: TComboBox): Int64;
begin
    Result := 0;
    if Combo.ItemIndex >= 0 then
        Result := NativeInt(Combo.Items.Objects[Combo.ItemIndex]);
end;

function AddCombo(Owner: TComponent; Parent: TWinControl; const Key: string;
    X, Y, W: Integer): TComboBox;
var
    L: TLabel;
begin
    L := TLabel.Create(Owner);
    L.Parent := Parent;
    L.SetBounds(X, Y, W, 18);
    L.Caption := TUIStateLoader.GetMessage('Terminal.' + Key);
    Result := TComboBox.Create(Owner);
    Result.Parent := Parent;
    Result.Style := csDropDownList;
    Result.SetBounds(X, Y + 20, W, 24);
    L.FocusControl := Result;
end;

function AddButton(Owner: TComponent; Parent: TWinControl; const Key: string;
    X, Y, W: Integer; Handler: TNotifyEvent): TButton;
begin
    Result := TButton.Create(Owner);
    Result.Parent := Parent;
    Result.SetBounds(X, Y, W, 25);
    Result.Caption := TUIStateLoader.GetMessage('Terminal.' + Key);
    Result.OnClick := Handler;
end;

function AddIconButton(Owner: TComponent; Parent: TWinControl; const Glyph, Key: string;
    X, Y: Integer; Handler: TNotifyEvent): TButton;
var
    Images: TImageList;
    Icon: TBitmap;
begin
    Result := AddButton(Owner, Parent, Key, X, Y, 23, Handler);
    Result.Hint := Result.Caption;
    Result.ShowHint := True;
    Result.Height := 23;
    if Glyph <> '+' then
    begin
        Result.Caption := Glyph;
        Exit;
    end;

    Images := TImageList.Create(Result);
    Images.Width := 9;
    Images.Height := 9;
    Result.Images := Images;
    Icon := TBitmap.Create;
    try
        Icon.SetSize(Images.Width, Images.Height);
        Icon.Canvas.Brush.Color := clFuchsia;
        Icon.Canvas.FillRect(Rect(0, 0, 9, 9));
        Icon.Canvas.Brush.Color := StyleServices.GetSystemColor(clBtnText);
        Icon.Canvas.FillRect(Rect(0, 4, 9, 5));
        Icon.Canvas.FillRect(Rect(4, 0, 5, 9));
        Result.ImageIndex := Images.AddMasked(Icon, clFuchsia);
    finally
        Icon.Free;
    end;
    Result.Caption := '';
    Result.ImageAlignment := iaCenter;
end;

procedure FillSetCombo(Combo: TComboBox; Conn: TFDConnection; UserID: Integer;
    IncludeNone: Boolean; PreferredID: Int64);
var
    Q: TFDQuery;
    I: Integer;
begin
    Q := TFDQuery.Create(nil);
    try
        Q.Connection := Conn;
        Q.SQL.Text := 'SELECT id, name FROM window_title_rule_sets WHERE user_id = :workspace ORDER BY name, id';
        Q.ParamByName('workspace').AsInteger := UserID;
        Q.Open;
        Combo.Items.BeginUpdate;
        try
            Combo.Items.Clear;
            if IncludeNone then
                Combo.Items.Add(TUIStateLoader.GetMessage('Terminal.TargetSetNone'));
            while not Q.Eof do
            begin
                Combo.Items.AddObject(Q.Fields[1].AsString, TObject(NativeInt(Q.Fields[0].AsLargeInt)));
                Q.Next;
            end;
            I := Combo.Items.IndexOfObject(TObject(NativeInt(PreferredID)));
            if (I < 0) and (Combo.Items.Count > 0) then
                I := 0;
            Combo.ItemIndex := I;
        finally
            Combo.Items.EndUpdate;
        end;
    finally
        Q.Free;
    end;
end;

function LoadRules(Conn: TFDConnection; UserID: Integer; ID: Int64): TArray<TTargetTitleRule>;
var
    Q: TFDQuery;
    Item: TTargetTitleRule;
begin
    Result := nil;
    if ID = 0 then
        Exit;
    Q := TFDQuery.Create(nil);
    try
        Q.Connection := Conn;
        Q.SQL.Text := 'SELECT r.effect, r.name, r.title_pattern, r.case_sensitive, r.enabled ' +
            'FROM window_title_rule_sets s JOIN window_title_set_rules r ON r.set_id = s.id ' +
            'WHERE s.id = :id AND s.user_id = :workspace ORDER BY r.id';
        Q.ParamByName('id').AsLargeInt := ID;
        Q.ParamByName('workspace').AsInteger := UserID;
        Q.Open;
        while not Q.Eof do
        begin
            Item.Deny := Q.Fields[0].AsString = 'deny';
            Item.Rule.Name := Q.Fields[1].AsString;
            Item.Rule.Pattern := Q.Fields[2].AsString;
            Item.Rule.CaseSensitive := Q.Fields[3].AsInteger <> 0;
            Item.Rule.Enabled := Q.Fields[4].AsInteger <> 0;
            Result := Result + [Item];
            Q.Next;
        end;
    finally
        Q.Free;
    end;
end;

function QuerySetName(const Context: IAppContext; const TitleKey: string; var Name: string): Boolean;
begin
    Result := InputQuery(TUIStateLoader.GetMessage('Terminal.' + TitleKey),
        TUIStateLoader.GetMessage('Terminal.TargetSetName'), Name);
    if not Result then
        Exit;
    Name := Trim(Name);
    Result := Name <> '';
    if not Result then
        Context.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Terminal.TargetSetNameRequired'));
end;

function RenameTitleRuleSet(const Context: IAppContext; UserID: Integer; ID: Int64; Name: string): Boolean;
begin
    Result := (ID <> 0) and QuerySetName(Context, 'TargetSetRename', Name);
    if Result then
        if Context.DBConnection.ExecSQL('UPDATE window_title_rule_sets SET name = ? WHERE id = ? AND user_id = ?',
            [Name, ID, UserID]) <> 1 then
            raise Exception.Create(TUIStateLoader.GetMessage('Terminal.TargetRuleError'));
end;

function EditTitleRuleSet(Owner: TComponent; const Context: IAppContext;
    UserID: Integer; var RuleSetID: Int64): Boolean;
const
    Effects: array[Boolean] of string = ('allow', 'deny');
var
    Conn: TFDConnection;
    Name: string;
    Rules: TArray<TTargetTitleRule>;
    ID: Int64;
begin
    Result := False;
    if UserID <= 0 then
        Exit;
    Conn := Context.DBConnection;
    ID := RuleSetID;
    Name := '';
    if ID = 0 then
    begin
        if not QuerySetName(Context, 'TargetSetCreate', Name) then
            Exit;
    end
    else
    begin
        if MessageDlg(TUIStateLoader.GetMessage('Terminal.TargetSetEditImpact',
            [Integer(Conn.ExecSQLScalar('SELECT COUNT(*) FROM snippet_window_rule_sets WHERE set_id = ? AND user_id = ?',
                [ID, UserID]))]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
            Exit;
        Rules := LoadRules(Conn, UserID, ID);
    end;
    if not TWindowDenyBuilderDialog.ExecuteRuleList(Owner, Context, Rules) then
        Exit;
    Conn.StartTransaction;
    try
        if ID = 0 then
        begin
            Conn.ExecSQL('INSERT INTO window_title_rule_sets(user_id, name) VALUES(?, ?)', [UserID, Name]);
            ID := Conn.ExecSQLScalar('SELECT last_insert_rowid()');
        end
        else
        begin
            if Integer(Conn.ExecSQLScalar('SELECT COUNT(*) FROM window_title_rule_sets WHERE id = ? AND user_id = ?',
                [ID, UserID])) <> 1 then
                raise Exception.Create(TUIStateLoader.GetMessage('Terminal.TargetRuleError'));
            Conn.ExecSQL('DELETE FROM window_title_set_rules WHERE set_id = ?', [ID]);
        end;
        for var Item in Rules do
            Conn.ExecSQL('INSERT INTO window_title_set_rules(set_id, effect, name, title_pattern, case_sensitive, enabled) ' +
                'VALUES(?, ?, ?, ?, ?, ?)', [ID, Effects[Item.Deny], Item.Rule.Name, Item.Rule.Pattern,
                Ord(Item.Rule.CaseSensitive), Ord(Item.Rule.Enabled)]);
        Conn.Commit;
        RuleSetID := ID;
        Result := True;
    except
        Conn.Rollback;
        raise;
    end;
end;

function TTitleRuleSetManager.WorkspaceID: Integer;
begin
    Result := Integer(SelectedID(FWorkspace));
end;

function TTitleRuleSetManager.SetID: Int64;
begin
    Result := SelectedID(FSets);
end;

procedure TTitleRuleSetManager.Reload(Sender: TObject);
begin
    FillSetCombo(FSets, FContext.DBConnection, WorkspaceID, False, SetID);
end;

procedure TTitleRuleSetManager.AddSet(Sender: TObject);
var
    ID: Int64;
begin
    ID := 0;
    try
        if EditTitleRuleSet(Self, FContext, WorkspaceID, ID) then
            FillSetCombo(FSets, FContext.DBConnection, WorkspaceID, False, ID);
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

procedure TTitleRuleSetManager.EditSet(Sender: TObject);
var
    ID: Int64;
begin
    ID := SetID;
    if ID = 0 then
        Exit;
    try
        if EditTitleRuleSet(Self, FContext, WorkspaceID, ID) then
            FillSetCombo(FSets, FContext.DBConnection, WorkspaceID, False, ID);
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

procedure TTitleRuleSetManager.RenameSet(Sender: TObject);
var
    ID: Int64;
begin
    ID := SetID;
    try
        if RenameTitleRuleSet(FContext, WorkspaceID, ID, FSets.Text) then
            FillSetCombo(FSets, FContext.DBConnection, WorkspaceID, False, ID);
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

procedure TTitleRuleSetManager.DeleteSet(Sender: TObject);
var
    ID: Int64;
    Conn: TFDConnection;
begin
    ID := SetID;
    if ID = 0 then
        Exit;
    try
        Conn := FContext.DBConnection;
        if Integer(Conn.ExecSQLScalar('SELECT COUNT(*) FROM snippet_window_rule_sets WHERE set_id = ?', [ID])) > 0 then
        begin
            FContext.MessagesHandler.ShowInfo(TUIStateLoader.GetMessage('Terminal.TargetSetInUse'));
            Exit;
        end;
        if MessageDlg(TUIStateLoader.GetMessage('Terminal.TargetSetConfirmDelete'), mtConfirmation,
            [mbYes, mbNo], 0) <> mrYes then
            Exit;
        Conn.ExecSQL('DELETE FROM window_title_rule_sets WHERE id = ? AND user_id = ?', [ID, WorkspaceID]);
        Reload(nil);
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

class procedure TSnippetTargetsDialog.ManageTitleRuleSets(Owner: TComponent; const Context: IAppContext);
var
    Dialog: TTitleRuleSetManager;
    Q: TFDQuery;
begin
    Dialog := TTitleRuleSetManager.CreateNew(Owner);
    try
        try
            Dialog.FContext := Context;
            Dialog.Caption := TUIStateLoader.GetMessage('Terminal.TargetSets');
            Dialog.BorderStyle := bsDialog;
            Dialog.Position := poOwnerFormCenter;
            Dialog.ClientWidth := 504;
            Dialog.ClientHeight := 124;
            Dialog.FWorkspace := AddCombo(Dialog, Dialog, 'TargetSetWorkspace', 12, 12, 480);
            Dialog.FSets := AddCombo(Dialog, Dialog, 'TargetSetLabel', 12, 65, 364);
            Q := TFDQuery.Create(nil);
            try
                Q.Connection := Context.DBConnection;
                Q.Open('SELECT id, name FROM users ORDER BY name COLLATE NOCASE, id');
                while not Q.Eof do
                begin
                    Dialog.FWorkspace.Items.AddObject(Q.Fields[1].AsString, TObject(NativeInt(Q.Fields[0].AsInteger)));
                    Q.Next;
                end;
            finally
                Q.Free;
            end;
            if Dialog.FWorkspace.Items.Count > 0 then
                Dialog.FWorkspace.ItemIndex := 0;
            Dialog.Reload(nil);
            Dialog.FWorkspace.OnChange := Dialog.Reload;
            AddIconButton(Dialog, Dialog, '+', 'TargetSetCreate', 381, 85, Dialog.AddSet);
            AddIconButton(Dialog, Dialog, #9881, 'TargetSetEdit', 409, 85, Dialog.EditSet);
            AddIconButton(Dialog, Dialog, #9999#65023, 'TargetSetRename', 437, 85, Dialog.RenameSet);
            AddIconButton(Dialog, Dialog, #55357#56785, 'TargetSetDelete', 465, 85, Dialog.DeleteSet);
            Dialog.ShowModal;
        except
            on E: Exception do
                Context.MessagesHandler.ShowError(E.Message);
        end;
    finally
        Dialog.Free;
    end;
end;

procedure TSnippetTargetsDialog.LoadTitleRuleSets(ASelectedID: Int64);
begin
    FillSetCombo(FTitleRuleSet, FContext.DBConnection, FUserID, True, ASelectedID);
    RefreshWindows(nil);
end;

procedure TSnippetTargetsDialog.CreateTitleRuleSet(Sender: TObject);
var
    ID: Int64;
begin
    ID := 0;
    try
        if EditTitleRuleSet(Self, FContext, FUserID, ID) then
            LoadTitleRuleSets(ID);
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

procedure TSnippetTargetsDialog.EditSelectedSet(Sender: TObject);
var
    ID: Int64;
begin
    ID := SelectedID(FTitleRuleSet);
    if ID = 0 then
        Exit;
    try
        if EditTitleRuleSet(Self, FContext, FUserID, ID) then
            LoadTitleRuleSets(ID);
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

class procedure TSnippetTargetsDialog.Execute(Owner: TComponent;
    const Context: IAppContext; UserID, SnippetID: Integer);
var
    Dialog: TSnippetTargetsDialog;
begin
    if (UserID <= 0) or (SnippetID <= 0) then
        Exit;
    Dialog := TSnippetTargetsDialog.CreateNew(Owner);
    try
        try
            Dialog.FContext := Context;
            Dialog.FUserID := UserID;
            Dialog.FSnippetID := SnippetID;
            Dialog.BuildTargetView;
            Dialog.ShowModal;
        except
            on E: Exception do
                Context.MessagesHandler.ShowError(E.Message);
        end;
    finally
        Dialog.Free;
    end;
end;

procedure TSnippetTargetsDialog.RenameSelectedSet(Sender: TObject);
var
    ID: Int64;
begin
    ID := SelectedID(FTitleRuleSet);
    try
        if RenameTitleRuleSet(FContext, FUserID, ID, FTitleRuleSet.Text) then
            LoadTitleRuleSets(ID);
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

procedure TSnippetTargetsDialog.ShowHelp(Sender: TObject);
var
    Help: TCustomHelpForm;
begin
    Help := TCustomHelpForm.Create(Self);
    try
        Help.SetContentHtml(Caption, TUIStateLoader.GetMessage('Terminal.TargetPreviewHelpBody'));
        Help.ShowModal;
    finally
        Help.Free;
    end;
end;

procedure TSnippetTargetsDialog.ResizeColumns(Sender: TObject);

    procedure Fit(View: TListView; const Percent: array of Integer);
    var
        W, I: Integer;
    begin
        W := View.ClientWidth - ScaleValue(20);
        if W > 0 then
            for I := 0 to High(Percent) do
                View.Columns[I].Width := W * Percent[I] div 100;
    end;

begin
    Fit(FRulesView, [20, 21, 35, 14, 10]);
    Fit(FWindows, [35, 16, 49]);
end;

procedure TSnippetTargetsDialog.BuildTargetView;
var
    B: TButton;
    Bottom: TPanel;
    RulesTop: Integer;
    MatchesOnlyState: TJSONValue;

    function AddLabel(Parent: TWinControl; const Key: string; Y, H: Integer): TLabel;
    begin
        Result := TLabel.Create(Self);
        Result.Parent := Parent;
        Result.AutoSize := False;
        Result.WordWrap := True;
        Result.SetBounds(12, Y, Parent.ClientWidth - 24, H);
        Result.Anchors := [akLeft, akTop, akRight];
        Result.Caption := TUIStateLoader.GetMessage('Terminal.' + Key);
    end;

    function AddTable(Parent: TWinControl; Y, H: Integer;
        const Keys: array of string): TListView;
    begin
        Result := TListView.Create(Self);
        Result.Parent := Parent;
        Result.SetBounds(12, Y, Parent.ClientWidth - 24, H);
        Result.Anchors := [akLeft, akTop, akRight];
        Result.ViewStyle := vsReport;
        Result.ReadOnly := True;
        Result.RowSelect := True;
        for var Key in Keys do
            Result.Columns.Add.Caption := TUIStateLoader.GetMessage(Key);
    end;

    function SetIcon(const Glyph, Key: string; X: Integer; Handler: TNotifyEvent): TButton;
    begin
        Result := AddIconButton(Self, Self, Glyph, Key, X, 32, Handler);
        Result.Anchors := [akTop, akRight];
    end;

begin
    Caption := TUIStateLoader.GetMessage('Terminal.TargetSettings');
    Position := poOwnerFormCenter;
    BorderStyle := bsSizeable;
    BorderIcons := [biSystemMenu, biMaximize];
    Font.Name := 'Segoe UI';
    Font.Size := 9;
    ClientWidth := 820;
    ClientHeight := 500;
    Constraints.MinWidth := 650;
    Constraints.MinHeight := 410;
    FTitleRuleSet := AddCombo(Self, Self, 'TargetSetLabel', 12, 12, 710);
    FTitleRuleSet.Anchors := [akLeft, akTop, akRight];
    SetIcon('+', 'TargetSetCreate', 729, CreateTitleRuleSet);
    FEditSetButton := SetIcon(#9881, 'TargetSetEdit', 757, EditSelectedSet);
    FRenameSetButton := SetIcon(#9999#65023, 'TargetSetRename', 785, RenameSelectedSet);
    RulesTop := 82;
    if HasLegacyRestrictions then
    begin
        AddLabel(Self, 'TargetLegacyNotice', 61, 34);
        Inc(RulesTop, 38);
    end;
    AddLabel(Self, 'TargetSetOverview', RulesTop - 19, 18);
    FRulesView := AddTable(Self, RulesTop, ClientHeight - RulesTop - 224,
        ['Terminal.TargetSetAction', 'Settings.DenyRulesColName', 'Settings.DenyRulesColPattern',
         'Terminal.TargetSetCase', 'Settings.DenyRulesColEnabled']);
    FRulesView.Anchors := [akLeft, akTop, akRight, akBottom];

    Bottom := TPanel.Create(Self);
    Bottom.Parent := Self;
    Bottom.Align := alBottom;
    Bottom.BevelOuter := bvNone;
    Bottom.Height := 216;
    AddIconButton(Self, Bottom, #8635, 'TargetRefreshWindows', 12, 1, RefreshWindows);
    AddIconButton(Self, Bottom, '?', 'TargetPreviewHelp', 40, 1, ShowHelp);
    FMatchesOnly := TCheckBox.Create(Self);
    FMatchesOnly.Parent := Bottom;
    FMatchesOnly.SetBounds(72, 1, Bottom.ClientWidth - 84, 23);
    FMatchesOnly.Anchors := [akLeft, akTop, akRight];
    FMatchesOnly.Caption := TUIStateLoader.GetMessage('Terminal.TargetPreviewMatchesOnly');
    MatchesOnlyState := AppState.ReadSection(MATCHES_ONLY_STATE);
    try
        FMatchesOnly.Checked := (MatchesOnlyState is TJSONTrue) or
            ((MatchesOnlyState is TJSONBool) and TJSONBool(MatchesOnlyState).AsBoolean);
    finally
        MatchesOnlyState.Free;
    end;
    FMatchesOnly.OnClick := MatchesOnlyClick;
    FStatus := AddLabel(Bottom, 'TargetPreviewDraft', 28, 32);
    FWindows := AddTable(Bottom, 62, 115, ['Terminal.TargetPreviewWindow',
        'Terminal.TargetPreviewDecision', 'Terminal.TargetPreviewReason']);

    B := AddButton(Self, Bottom, 'TargetSave', Bottom.ClientWidth - 218, 185, 100, Save);
    B.Anchors := [akTop, akRight];
    B.Default := True;
    B := AddButton(Self, Bottom, 'TargetCancel', Bottom.ClientWidth - 112, 185, 100, nil);
    B.Anchors := [akTop, akRight];
    B.Cancel := True;
    B.ModalResult := mrCancel;
    FTitleRuleSet.OnChange := RefreshWindows;
    OnResize := ResizeColumns;
    ResizeColumns(nil);
    LoadTitleRuleSets(FContext.DBConnection.ExecSQLScalar(
        'SELECT COALESCE((SELECT set_id FROM snippet_window_rule_sets WHERE snippet_id = ? AND user_id = ?), 0)',
        [FSnippetID, FUserID]));
end;

procedure TSnippetTargetsDialog.MatchesOnlyClick(Sender: TObject);
begin
    AppState.WriteSection(MATCHES_ONLY_STATE, TJSONBool.Create(FMatchesOnly.Checked));
    RefreshWindows(Sender);
end;

procedure TSnippetTargetsDialog.RefreshWindows(Sender: TObject);
var
    Windows: TArray<TWindowMonitorInfo>;
    Window, Current: TWindowMonitorInfo;
    Draft: TSnippetTargetDraft;
    Detail: TTargetPolicyDetail;
    Allowed: Boolean;
    Reason, Text: string;
    Row: TListItem;
    Rules: TArray<TTargetTitleRule>;
    Options: TRegExOptions;
    Matches: Boolean;

    function HasMatch(const Title: string): Boolean;
    begin
        if Title <> '' then
            for var Item in Rules do
                if Item.Rule.Enabled then
                begin
                    Options := [];
                    if not Item.Rule.CaseSensitive then
                        Options := [roIgnoreCase];
                    if TRegexSafety.TryMatch(Title, Item.Rule.Pattern, Options, Matches) and Matches then
                        Exit(True);
                end;
        Result := False;
    end;

begin
    Draft := Default(TSnippetTargetDraft);
    Draft.ReplaceTitleRuleSet := True;
    Draft.TitleRuleSetID := SelectedID(FTitleRuleSet);
    Draft.ReplaceMetadata := True;
    FEditSetButton.Enabled := Draft.TitleRuleSetID <> 0;
    FRenameSetButton.Enabled := FEditSetButton.Enabled;
    FStatus.Caption := TUIStateLoader.GetMessage('Terminal.TargetPreviewDraft');
    try
        Rules := LoadRules(FContext.DBConnection, FUserID, Draft.TitleRuleSetID);
    except
        FRulesView.Items.Clear;
        FWindows.Items.Clear;
        FStatus.Caption := TUIStateLoader.GetMessage('Terminal.TargetRuleError');
        Exit;
    end;
    FRulesView.Items.BeginUpdate;
    try
        FRulesView.Items.Clear;
        for var Item in Rules do
        begin
            Row := FRulesView.Items.Add;
            if Item.Deny then
                Row.Caption := TUIStateLoader.GetMessage('Terminal.TargetSetDenyRules')
            else
                Row.Caption := TUIStateLoader.GetMessage('Terminal.TargetSetAllowRules');
            Row.SubItems.Add(Item.Rule.Name);
            Row.SubItems.Add(Item.Rule.Pattern);
            if Item.Rule.CaseSensitive then
                Row.SubItems.Add(TUIStateLoader.GetMessage('Settings.DenyRulesOn'))
            else
                Row.SubItems.Add(TUIStateLoader.GetMessage('Settings.DenyRulesOff'));
            if Item.Rule.Enabled then
                Row.SubItems.Add(TUIStateLoader.GetMessage('Settings.DenyRulesOn'))
            else
                Row.SubItems.Add(TUIStateLoader.GetMessage('Settings.DenyRulesOff'));
        end;
    finally
        FRulesView.Items.EndUpdate;
    end;
    FWindows.Items.BeginUpdate;
    try
        FWindows.Items.Clear;
        try
            if Assigned(GWinMonitor) then
                Windows := GWinMonitor.GetVisibleWindowsInfo;
            for Window in Windows do
            begin
                if Window.HWND = Handle then
                    Continue;
                Detail := Default(TTargetPolicyDetail);
                Reason := 'Terminal.TargetPreviewGlobal';
                Allowed := False;
                if GWinMonitor.TryGetAllowedTarget(Window.HWND, Current) then
                    Allowed := PreviewSnippetWindow(FContext.DBConnection, FSnippetID, FUserID,
                        Current, Windows, Draft, Reason, Detail)
                else
                    Current := Window;
                if FMatchesOnly.Checked and not HasMatch(Current.WindowTitle) then
                    Continue;
                Row := FWindows.Items.Add;
                Row.Caption := Window.WindowTitle + ' · ' + Window.ExeName;
                if Allowed then
                    Row.SubItems.Add(TUIStateLoader.GetMessage('Terminal.TargetPreviewAllowed'))
                else
                    Row.SubItems.Add(TUIStateLoader.GetMessage('Terminal.TargetPreviewBlocked'));
                Text := '';
                if Reason <> '' then
                    Text := TUIStateLoader.GetMessage(Reason);
                if Length(Detail.MatchedSetDenies) > 0 then
                    Text := Text + ' ' + TUIStateLoader.GetMessage('Terminal.TargetSetDenyRules') + ': ' +
                        string.Join(', ', Detail.MatchedSetDenies);
                if Length(Detail.MatchedSetAllows) > 0 then
                    Text := Text + ' ' + TUIStateLoader.GetMessage('Terminal.TargetSetAllowRules') + ': ' +
                        string.Join(', ', Detail.MatchedSetAllows);
                Row.SubItems.Add(Trim(Text));
            end;
            if FWindows.Items.Count = 0 then
                if FMatchesOnly.Checked then
                    FStatus.Caption := TUIStateLoader.GetMessage('Terminal.TargetPreviewNoMatches')
                else
                    FStatus.Caption := TUIStateLoader.GetMessage('Terminal.TargetPreviewNoWindows');
        except
            on E: Exception do
            begin
                FWindows.Items.Clear;
                FStatus.Caption := TUIStateLoader.GetMessage('Terminal.TargetRuleError');
            end;
        end;
    finally
        FWindows.Items.EndUpdate;
    end;
end;

function TSnippetTargetsDialog.HasLegacyRestrictions: Boolean;
begin
    Result := Integer(FContext.DBConnection.ExecSQLScalar(
        'SELECT EXISTS(SELECT 1 FROM snippet_hosts WHERE snippet_id = ?) OR ' +
        'EXISTS(SELECT 1 FROM snippet_window_rules WHERE snippet_id = ? AND (notes = ? OR notes LIKE ?))',
        [FSnippetID, FSnippetID, SnippetTargetDialogRule, HostMetadataRulePrefix + '%'])) <> 0;
end;

procedure TSnippetTargetsDialog.Save(Sender: TObject);
var
    Conn: TFDConnection;
    RuleSetID: Int64;
begin
    Conn := FContext.DBConnection;
    RuleSetID := SelectedID(FTitleRuleSet);
    try
        if HasLegacyRestrictions and (MessageDlg(TUIStateLoader.GetMessage('Terminal.TargetLegacyConfirm'),
            mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
            Exit;
        Conn.StartTransaction;
        try
            Conn.ExecSQL('DELETE FROM snippet_window_rule_sets WHERE snippet_id = ? AND user_id = ?', [FSnippetID, FUserID]);
            if RuleSetID <> 0 then
                if Conn.ExecSQL('INSERT INTO snippet_window_rule_sets(snippet_id, user_id, set_id) ' +
                    'SELECT s.id, s.user_id, r.id FROM snippets s JOIN window_title_rule_sets r ON r.user_id = s.user_id ' +
                    'WHERE s.id = ? AND s.user_id = ? AND r.id = ?', [FSnippetID, FUserID, RuleSetID]) <> 1 then
                    raise Exception.Create(TUIStateLoader.GetMessage('Terminal.TargetRuleError'));
            Conn.ExecSQL('DELETE FROM snippet_hosts WHERE snippet_id = ? ' +
                'AND EXISTS(SELECT 1 FROM snippets WHERE id = ? AND user_id = ?)', [FSnippetID, FSnippetID, FUserID]);
            Conn.ExecSQL('DELETE FROM snippet_window_rules WHERE snippet_id = ? AND (notes = ? OR notes LIKE ?) ' +
                'AND EXISTS(SELECT 1 FROM snippets WHERE id = ? AND user_id = ?)',
                [FSnippetID, SnippetTargetDialogRule, HostMetadataRulePrefix + '%', FSnippetID, FUserID]);
            Conn.Commit;
        except
            Conn.Rollback;
            raise;
        end;
        ModalResult := mrOk;
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

end.
