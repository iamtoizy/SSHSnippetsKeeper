unit SnippetTargetsUI;

interface

uses
    Core.Interfaces.App,
    HostRepository,
    System.Classes,
    System.UITypes,
    Vcl.Controls,
    Vcl.Forms,
    Vcl.StdCtrls,
    Vcl.CheckLst;

type
    TSnippetTargetsDialog = class(TForm)
    private
        FContext: IAppContext;
        FUserID, FSnippetID: Integer;
        FHosts: TCheckListBox;
        FAllow, FDeny: TEdit;
        FMode, FLiteral: TComboBox;
        FAdvanced: TWinControl;
        FModeHint: TLabel;
        FSimpleLocked, FLoadedLiteral: Boolean;
        FLastMode: Integer;
        FMetadata: THostMetadataConditions;
        FMetadataChanged, FMultipleMetadata: Boolean;
        FInventoryHostID: Int64;
        FGroups: TCheckListBox;
        procedure ChangeMode(Sender: TObject);
        function DetectMode: Integer;
        function AllowPatternMode: string;
        procedure ShowHelp(Sender: TObject);
        function CollectDraft: TSnippetTargetDraft;
        function PreviewVerdict(const Reason: string; const Detail: TTargetPolicyDetail): string;
        procedure EditMetadata(Sender: TObject);
        procedure LoadMetadata;
        procedure StoreMetadata;
        procedure LoadHosts;
        procedure AddHost(Sender: TObject);
        procedure EditHost(Sender: TObject);
        procedure EditHostDetails(HostID: Int64);
        procedure EditHostRules(Sender: TObject);
        procedure EditGroups(Sender: TObject);
        function SelectedHostID: Int64;
        function CreateInventoryDialog(const Key: string; Height: Integer): TSnippetTargetsDialog;
        procedure SaveHostRules(Sender: TObject);
        procedure SaveGroups(Sender: TObject);
        procedure AddGroup(Sender: TObject);
        procedure RenameGroup(Sender: TObject);
        procedure ChangeGroup(const DialogTitle: string; GroupID: Int64; const CurrentName: string);
        procedure LoadGroups;
        procedure AddButton(const Key: string; X, Y, W: Integer; Click: TNotifyEvent;
            Modal: Integer = mrNone; Container: TWinControl = nil);
        procedure AddPatternFields(AllowY, DenyY: Integer);
        procedure LoadRules(ForHost: Boolean);
        function ValidateRules: Boolean;
        procedure StoreRules(ForHost: Boolean);
        procedure BuildPattern(Sender: TObject);
        procedure Save(Sender: TObject);
        procedure Preview(Sender: TObject);
    public
        class procedure Execute(Owner: TComponent; const Context: IAppContext;
            UserID, SnippetID: Integer); static;
    end;

implementation

uses
    BaseFormUI,
    Common.Localization,
    Common.RegexSafety,
    CustomHelpFormUI,
    FireDAC.Comp.Client,
    System.RegularExpressions,
    System.SysUtils,
    UI.ListViewColumnSizing,
    Vcl.ComCtrls,
    Vcl.Dialogs,
    Vcl.ExtCtrls,
    WindowDenyBuilderUI,
    WindowMonitor;

type
    TTargetPolicyPreview = class(TEscapeCloseForm)
    private
        FReport: TListView;
        FStatus: TLabel;
        FColumnFitter: TListViewColumnFitter;
        procedure ShowHelp(Sender: TObject);
        procedure FitOnShow(Sender: TObject);
        procedure FitOnResize(Sender: TObject);
        procedure BuildView;
    end;

procedure TTargetPolicyPreview.BuildView;
var
    Footer: TPanel;
    HelpButton: TButton;
begin
    Caption := TUIStateLoader.GetMessage('Terminal.TargetPreview');
    Position := poOwnerFormCenter;
    BorderStyle := bsSizeable;
    BorderIcons := [biSystemMenu, biMaximize];
    ClientWidth := 760;
    ClientHeight := 400;
    Constraints.MinWidth := 490;
    Constraints.MinHeight := 240;

    Footer := TPanel.Create(Self);
    Footer.Parent := Self;
    Footer.Align := alBottom;
    Footer.BevelOuter := bvNone;
    Footer.Height := 64;
    FStatus := TLabel.Create(Self);
    FStatus.Parent := Footer;
    FStatus.SetBounds(8, 6, 440, 50);
    FStatus.AutoSize := False;
    FStatus.WordWrap := True;
    FStatus.Anchors := [akLeft, akTop, akRight];
    HelpButton := TButton.Create(Self);
    HelpButton.Parent := Footer;
    HelpButton.SetBounds(Footer.ClientWidth - 104, 30, 96, 25);
    HelpButton.Anchors := [akTop, akRight];
    HelpButton.Caption := TUIStateLoader.GetMessage('Terminal.TargetPreviewHelp');
    HelpButton.OnClick := ShowHelp;
    FStatus.Width := HelpButton.Left - FStatus.Left - 8;

    FReport := TListView.Create(Self);
    FReport.Parent := Self;
    FReport.Align := alClient;
    FReport.ViewStyle := vsReport;
    FReport.ReadOnly := True;
    FReport.RowSelect := True;
    FReport.ShowColumnHeaders := True;
    FReport.Columns.Add.Caption := TUIStateLoader.GetMessage('Terminal.TargetPreviewWindow');
    FReport.Columns.Add.Caption := TUIStateLoader.GetMessage('Terminal.TargetPreviewProcess');
    FReport.Columns.Add.Caption := TUIStateLoader.GetMessage('Terminal.TargetPreviewDecision');
    FColumnFitter := TListViewColumnFitter.Create(Self, FReport, 160);
    OnShow := FitOnShow;
    OnResize := FitOnResize;
end;

procedure TTargetPolicyPreview.ShowHelp(Sender: TObject);
begin
    ShowCustomHelpHtml(Caption, TUIStateLoader.GetMessage('Terminal.TargetPreviewHelpBody'));
end;

procedure TTargetPolicyPreview.FitOnShow(Sender: TObject);
begin
    FReport.HandleNeeded;
    FColumnFitter.Fit;
    FColumnFitter.ApplyCached;
end;

procedure TTargetPolicyPreview.FitOnResize(Sender: TObject);
begin
    FColumnFitter.ForgetUserResize;
    FColumnFitter.ApplyCached;
    FColumnFitter.ApplyCached;
end;

procedure TSnippetTargetsDialog.AddButton(const Key: string; X, Y, W: Integer;
    Click: TNotifyEvent; Modal: Integer; Container: TWinControl);
var
    B: TButton;
begin
    B := TButton.Create(Self);
    if Assigned(Container) then
        B.Parent := Container
    else
        B.Parent := Self;
    B.SetBounds(X, Y, W, 25);
    B.Caption := TUIStateLoader.GetMessage('Terminal.' + Key);
    B.OnClick := Click;
    B.ModalResult := Modal;
    B.Cancel := Modal = mrCancel;
end;

procedure TSnippetTargetsDialog.AddPatternFields(AllowY, DenyY: Integer);
    function PatternEdit(const Key: string; Y: Integer): TEdit;
    var
        L: TLabel;
    begin
        L := TLabel.Create(Self);
        if Assigned(FAdvanced) then
            L.Parent := FAdvanced
        else
            L.Parent := Self;
        L.SetBounds(12, Y, 420, 18);
        L.Caption := TUIStateLoader.GetMessage('Terminal.' + Key);
        Result := TEdit.Create(Self);
        Result.Parent := L.Parent;
        Result.SetBounds(12, Y + 20, 382, 24);
        L.FocusControl := Result;
    end;
begin
    FAllow := PatternEdit('TargetAllowPattern', AllowY);
    FDeny := PatternEdit('TargetDenyPattern', DenyY);
    AddButton('TargetBuild', 400, AllowY + 19, 108, BuildPattern, mrNone, FAdvanced);
    AddButton('TargetBuild', 400, DenyY + 19, 108, BuildPattern, mrNone, FAdvanced);
end;

class procedure TSnippetTargetsDialog.Execute(Owner: TComponent;
    const Context: IAppContext; UserID, SnippetID: Integer);
var
    Dialog: TSnippetTargetsDialog;
    Panel: TPanel;
    Prompt: TLabel;
    Window: TWindowMonitorInfo;
begin
    if (UserID <= 0) or (SnippetID <= 0) then
        Exit;
    Dialog := TSnippetTargetsDialog.CreateNew(Owner);
    try
        Dialog.FContext := Context;
        Dialog.FUserID := UserID;
        Dialog.FSnippetID := SnippetID;
        Dialog.Caption := TUIStateLoader.GetMessage('Terminal.TargetSettings');
        Dialog.Position := poOwnerFormCenter;
        Dialog.BorderStyle := bsDialog;
        Dialog.ClientWidth := 520;
        Dialog.ClientHeight := 420;
        Prompt := TLabel.Create(Dialog);
        Prompt.Parent := Dialog;
        Prompt.SetBounds(12, 8, 496, 18);
        Prompt.Caption := TUIStateLoader.GetMessage('Terminal.TargetModePrompt');
        Dialog.FMode := TComboBox.Create(Dialog);
        Dialog.FMode.Parent := Dialog;
        Dialog.FMode.SetBounds(12, 28, 496, 24);
        Dialog.FMode.Style := csDropDownList;
        Dialog.FMode.Items.Add(TUIStateLoader.GetMessage('Terminal.TargetModeNone'));
        Dialog.FMode.Items.Add(TUIStateLoader.GetMessage('Terminal.TargetModeTitle'));
        Dialog.FMode.Items.Add(TUIStateLoader.GetMessage('Terminal.TargetModeAdvanced'));
        Prompt.FocusControl := Dialog.FMode;
        Dialog.FModeHint := TLabel.Create(Dialog);
        Dialog.FModeHint.Parent := Dialog;
        Dialog.FModeHint.SetBounds(12, 68, 496, 18);
        Dialog.FLiteral := TComboBox.Create(Dialog);
        Dialog.FLiteral.Parent := Dialog;
        Dialog.FLiteral.SetBounds(12, 90, 496, 24);
        if Assigned(GWinMonitor) then
            for Window in GWinMonitor.GetVisibleWindowsInfo do
                if (Trim(Window.WindowTitle) <> '') and
                    (Dialog.FLiteral.Items.IndexOf(Window.WindowTitle) < 0) then
                    Dialog.FLiteral.Items.Add(Window.WindowTitle);
        Dialog.FModeHint.FocusControl := Dialog.FLiteral;
        Panel := TPanel.Create(Dialog);
        Panel.Parent := Dialog;
        Panel.BevelOuter := bvNone;
        Panel.SetBounds(0, 54, 520, 324);
        Dialog.FAdvanced := Panel;
        Dialog.FHosts := TCheckListBox.Create(Dialog);
        Dialog.FHosts.Parent := Panel;
        Dialog.FHosts.SetBounds(12, 12, 496, 138);
        Dialog.LoadHosts;
        Dialog.AddButton('TargetAddHost', 12, 158, 112, Dialog.AddHost, mrNone, Panel);
        Dialog.AddButton('TargetEditHost', 130, 158, 132, Dialog.EditHost, mrNone, Panel);
        Dialog.AddButton('TargetHostGroups', 268, 158, 112, Dialog.EditGroups, mrNone, Panel);
        Dialog.AddButton('TargetHostRules', 386, 158, 122, Dialog.EditHostRules, mrNone, Panel);
        Dialog.AddPatternFields(194, 244);
        Dialog.AddButton('TargetMetadata', 12, 298, 280, Dialog.EditMetadata, mrNone, Panel);
        Dialog.AddButton('TargetPreview', 12, 384, 184, Dialog.Preview);
        Dialog.AddButton('TargetPreviewHelp', 202, 384, 102, Dialog.ShowHelp);
        Dialog.AddButton('TargetSave', 310, 384, 96, Dialog.Save);
        Dialog.AddButton('TargetCancel', 412, 384, 96, nil, mrCancel);
        Dialog.LoadRules(False);
        Dialog.LoadMetadata;
        Dialog.FSimpleLocked := Context.DBConnection.ExecSQLScalar(
            'SELECT EXISTS(SELECT 1 FROM snippet_window_rules WHERE snippet_id = ? AND enabled = 1 ' +
            'AND COALESCE(notes, '''') <> ? AND COALESCE(notes, '''') NOT LIKE ?)',
            [SnippetID, SnippetTargetDialogRule, HostMetadataRulePrefix + '%']) = 1;
        Dialog.FLastMode := Dialog.DetectMode;
        if Dialog.FLoadedLiteral and (Dialog.FLastMode = 2) then
            Dialog.FAllow.Text := TRegEx.Escape(Dialog.FLiteral.Text);
        Dialog.FMode.ItemIndex := Dialog.FLastMode;
        Dialog.ChangeMode(nil);
        Dialog.FMode.OnChange := Dialog.ChangeMode;
        Dialog.ShowModal;
    finally
        Dialog.Free;
    end;
end;

function TSnippetTargetsDialog.DetectMode: Integer;
begin
    Result := 2;
    if FSimpleLocked or (FDeny.Text <> '') or (FMetadata[0] <> '') or (FMetadata[1] <> '') or
        FMultipleMetadata then
        Exit;
    for var I := 0 to FHosts.Items.Count - 1 do
        if FHosts.Checked[I] then
            Exit;
    if FLoadedLiteral then
        Exit(1);
    if FAllow.Text = '' then
        Result := 0;
end;

procedure TSnippetTargetsDialog.ChangeMode(Sender: TObject);
var
    NewMode: Integer;
begin
    NewMode := FMode.ItemIndex;
    if (NewMode <> FLastMode) and (NewMode < 2) and (DetectMode = 2) then
    begin
        FMode.ItemIndex := FLastMode;
        FContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Terminal.TargetModeKeepRules'));
        Exit;
    end;
    if (NewMode = 2) and (FLastMode = 1) then
    begin
        FAllow.Text := TRegEx.Escape(Trim(FLiteral.Text));
        FLoadedLiteral := False;
    end;
    FLastMode := NewMode;
    FAdvanced.Visible := NewMode = 2;
    FLiteral.Visible := NewMode = 1;
    FModeHint.Visible := NewMode <> 2;
    if NewMode = 1 then
        FModeHint.Caption := TUIStateLoader.GetMessage('Terminal.TargetModeTitleHint')
    else
        FModeHint.Caption := TUIStateLoader.GetMessage('Terminal.TargetModeNoneHint');
    for var I := 0 to ControlCount - 1 do
        if (Controls[I] is TButton) then
            if NewMode = 2 then
                Controls[I].Top := 384
            else
                Controls[I].Top := 128;
    if NewMode = 2 then
        ClientHeight := 420
    else
        ClientHeight := 164;
end;

function TSnippetTargetsDialog.AllowPatternMode: string;
begin
    if Assigned(FMode) and (FMode.ItemIndex = 1) then
        Result := 'contains'
    else
        Result := 'regex';
end;

function MetadataCaption(const Condition: string): string;
var
    FieldName, Value, LabelKey: string;
begin
    if not ParseHostMetadataCondition(Condition, FieldName, Value) then
        Exit(Condition);
    if FieldName = 'env' then
        LabelKey := 'Terminal.TargetEnvironment'
    else if FieldName = 'name' then
        LabelKey := 'Terminal.TargetHostName'
    else
        LabelKey := 'Terminal.TargetGroupName';
    Result := TUIStateLoader.GetMessage(LabelKey) + ': ' + Value;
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

procedure TSnippetTargetsDialog.EditMetadata(Sender: TObject);
const
    LabelKeys: array[0..1] of string = ('TargetMetadataAllow', 'TargetMetadataDeny');
var
    Dialog: TSnippetTargetsDialog;
    Q: TFDQuery;
    Choices: TStringList;
    Pickers: array[0..1] of TComboBox;
    Prompt: TLabel;
    I, Index: Integer;
    Condition, FieldName, Value: string;
begin
    if FMultipleMetadata then
    begin
        FContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Terminal.TargetMetadataMultiple'));
        Exit;
    end;
    Dialog := TSnippetTargetsDialog.CreateNew(Self);
    try
        Dialog.Caption := TUIStateLoader.GetMessage('Terminal.TargetMetadata');
        Dialog.Position := poOwnerFormCenter;
        Dialog.BorderStyle := bsDialog;
        Dialog.ClientWidth := 520;
        Dialog.ClientHeight := 184;
        Choices := TStringList.Create;
        try
            Choices.Add('');
            Q := TFDQuery.Create(nil);
            try
                Q.Connection := FContext.DBConnection;
                Q.SQL.Text := 'SELECT 0 AS ord, ''env='' || trim(env) AS condition FROM hosts ' +
                    'WHERE user_id = :workspace AND trim(env) <> '''' UNION ' +
                    'SELECT 1, ''name='' || trim(name) FROM hosts WHERE user_id = :workspace AND trim(name) <> '''' UNION ' +
                    'SELECT 2, ''group='' || trim(name) FROM host_groups WHERE user_id = :workspace AND trim(name) <> '''' ' +
                    'ORDER BY 1, 2';
                Q.ParamByName('workspace').AsInteger := FUserID;
                Q.Open;
                while not Q.Eof do
                begin
                    Choices.Add(Q.Fields[1].AsString);
                    Q.Next;
                end;
            finally
                Q.Free;
            end;
            for I := Low(FMetadata) to High(FMetadata) do
            begin
                Condition := FMetadata[I];
                if ParseHostMetadataCondition(Condition, FieldName, Value) then
                    Condition := FieldName + '=' + Value;
                if Choices.IndexOf(Condition) < 0 then
                    Choices.Add(Condition);
            end;
            for I := Low(Pickers) to High(Pickers) do
            begin
                Prompt := TLabel.Create(Dialog);
                Prompt.Parent := Dialog;
                Prompt.SetBounds(12, 12 + I * 66, 480, 18);
                Prompt.Caption := TUIStateLoader.GetMessage('Terminal.' + LabelKeys[I]);
                Pickers[I] := TComboBox.Create(Dialog);
                Pickers[I].Parent := Dialog;
                Pickers[I].Style := csDropDownList;
                Pickers[I].SetBounds(12, 33 + I * 66, Dialog.ClientWidth - 24, 24);
                Prompt.FocusControl := Pickers[I];
                Pickers[I].Items.Add(TUIStateLoader.GetMessage('Terminal.TargetMetadataNone'));
                for Index := 1 to Choices.Count - 1 do
                    Pickers[I].Items.Add(MetadataCaption(Choices[Index]));
                Condition := FMetadata[I];
                if ParseHostMetadataCondition(Condition, FieldName, Value) then
                    Condition := FieldName + '=' + Value;
                Pickers[I].ItemIndex := Choices.IndexOf(Condition);
            end;
            Dialog.AddButton('TargetPreviewHelp', 12, 146, 96, ShowHelp);
            Dialog.AddButton('TargetSave', Dialog.ClientWidth - 212, 146, 96, nil, mrOk);
            Dialog.AddButton('TargetCancel', Dialog.ClientWidth - 108, 146, 96, nil, mrCancel);
            if Dialog.ShowModal = mrOk then
                for I := Low(Pickers) to High(Pickers) do
                begin
                    Condition := Choices[Pickers[I].ItemIndex];
                    if Condition <> FMetadata[I] then
                    begin
                        FMetadata[I] := Condition;
                        FMetadataChanged := True;
                    end;
                end;
        finally
            Choices.Free;
        end;
    finally
        Dialog.Free;
    end;
end;

procedure TSnippetTargetsDialog.LoadMetadata;
var
    Q: TFDQuery;
    Index: Integer;
    Seen: array[0..1] of Boolean;
begin
    Seen[0] := False;
    Seen[1] := False;
    Q := TFDQuery.Create(nil);
    try
        Q.Connection := FContext.DBConnection;
        Q.SQL.Text := 'SELECT effect, notes FROM snippet_window_rules WHERE snippet_id = :id ' +
            'AND enabled = 1 AND notes LIKE :prefix ORDER BY id';
        Q.ParamByName('id').AsInteger := FSnippetID;
        Q.ParamByName('prefix').AsString := HostMetadataRulePrefix + '%';
        Q.Open;
        while not Q.Eof do
        begin
            Index := Ord(Q.Fields[0].AsString = 'deny');
            FMultipleMetadata := FMultipleMetadata or Seen[Index];
            Seen[Index] := True;
            FMetadata[Index] := Copy(Q.Fields[1].AsString, Length(HostMetadataRulePrefix) + 1, MaxInt);
            Q.Next;
        end;
    finally
        Q.Free;
    end;
end;

procedure TSnippetTargetsDialog.StoreMetadata;
const
    Effects: array[0..1] of string = ('allow', 'deny');
var
    Conn: TFDConnection;
begin
    Conn := FContext.DBConnection;
    Conn.ExecSQL('DELETE FROM snippet_window_rules WHERE snippet_id = ? AND enabled = 1 AND notes LIKE ?',
        [FSnippetID, HostMetadataRulePrefix + '%']);
    for var I := Low(FMetadata) to High(FMetadata) do
        if Trim(FMetadata[I]) <> '' then
            Conn.ExecSQL('INSERT INTO snippet_window_rules(snippet_id, effect, notes) VALUES(?, ?, ?)',
                [FSnippetID, Effects[I], HostMetadataRulePrefix + Trim(FMetadata[I])]);
end;

function TSnippetTargetsDialog.CollectDraft: TSnippetTargetDraft;
begin
    Result := Default(TSnippetTargetDraft);
    for var I := 0 to FHosts.Items.Count - 1 do
        if FHosts.Checked[I] then
            Result.Hosts := Result.Hosts + [Int64(NativeInt(FHosts.Items.Objects[I]))];
    Result.ReplaceMetadata := FMetadataChanged;
    Result.Metadata := FMetadata;
    if FMode.ItemIndex = 0 then
        Exit;
    Result.LiteralTitle := FMode.ItemIndex = 1;
    if Result.LiteralTitle then
    begin
        Result.AllowTitle := Trim(FLiteral.Text);
        Exit;
    end;
    Result.AllowTitle := Trim(FAllow.Text);
    Result.DenyTitle := Trim(FDeny.Text);
end;

function TSnippetTargetsDialog.PreviewVerdict(const Reason: string;
    const Detail: TTargetPolicyDetail): string;
var
    Key: string;
begin
    Key := Reason;
    if Key = '' then
        Key := 'Terminal.TargetPreviewAllowed';
    Result := TUIStateLoader.GetMessage(Key);
    if Detail.HostName <> '' then
    begin
        Result := Result + ' · ' + TUIStateLoader.GetMessage('Terminal.TargetHostName') + ': ' + Detail.HostName;
        if Detail.Environment <> '' then
            Result := Result + ' · ' + MetadataCaption('env=' + Detail.Environment);
    end;
    if Detail.Condition <> '' then
    begin
        if Reason = 'Terminal.TargetNoAllow' then
            Result := TUIStateLoader.GetMessage('Terminal.TargetMetadataMismatch') + ' · ' +
                TUIStateLoader.GetMessage('Terminal.TargetRequired') + ': ' + MetadataCaption(Detail.Condition) +
                ' · ' + TUIStateLoader.GetMessage('Terminal.TargetHostName') + ': ' + Detail.HostName +
                ' · ' + TUIStateLoader.GetMessage('Terminal.TargetEnvironment') + ': ' + Detail.Environment
        else
            Result := Result + ' · ' + MetadataCaption(Detail.Condition);
    end;
    if (Reason <> '') and Detail.TitleMatched then
        Result := TUIStateLoader.GetMessage('Terminal.TargetTitleMatched') + ' ' + Result;
end;

procedure TSnippetTargetsDialog.Preview(Sender: TObject);
var
    Dialog: TTargetPolicyPreview;
    Row: TListItem;
    Window, Current: TWindowMonitorInfo;
    Windows: TArray<TWindowMonitorInfo>;
    Reason: string;
    Detail: TTargetPolicyDetail;
    Draft: TSnippetTargetDraft;
    Allowed, Blocked: Integer;
begin
    if not ValidateRules then
        Exit;
    Draft := CollectDraft;
    Dialog := TTargetPolicyPreview.CreateNew(Self);
    try
        Dialog.BuildView;
        Dialog.Initialize(FContext);
        Dialog.FStatus.Caption := TUIStateLoader.GetMessage('Terminal.TargetPreviewDraft');
        Allowed := 0;
        Blocked := 0;
        try
            if Assigned(GWinMonitor) then
                Windows := GWinMonitor.GetVisibleWindowsInfo;
            for Window in Windows do
            begin
                Detail := Default(TTargetPolicyDetail);
                Reason := 'Terminal.TargetPreviewGlobal';
                if GWinMonitor.TryGetAllowedTarget(Window.HWND, Current) and
                    PreviewSnippetWindow(FContext.DBConnection, FSnippetID, FUserID, Current, Windows,
                        Draft, Reason, Detail) then
                    Inc(Allowed)
                else
                    Inc(Blocked);
                Row := Dialog.FReport.Items.Add;
                Row.Caption := Window.WindowTitle;
                Row.SubItems.Add(Window.ExeName);
                Row.SubItems.Add(PreviewVerdict(Reason, Detail));
            end;
            Dialog.FStatus.Caption := Dialog.FStatus.Caption + sLineBreak +
                TUIStateLoader.GetMessage('Terminal.TargetPreviewCounts', [Allowed, Blocked]);
        except
            on E: Exception do
            begin
                Dialog.FReport.Items.Clear;
                Dialog.FStatus.Caption := TUIStateLoader.GetMessage('Terminal.TargetRuleError');
            end;
        end;
        Dialog.ShowModal;
    finally
        Dialog.Free;
    end;
end;

procedure TSnippetTargetsDialog.LoadHosts;
var
    Q: TFDQuery;
    I: Integer;
begin
    Q := TFDQuery.Create(nil);
    FHosts.Items.BeginUpdate;
    try
        Q.Connection := FContext.DBConnection;
        Q.SQL.Text := 'SELECT h.id, h.name, h.hostname, EXISTS(SELECT 1 FROM snippet_hosts sh ' +
            'WHERE sh.host_id = h.id AND sh.snippet_id = :snippet) FROM hosts h ' +
            'WHERE h.user_id = :workspace ORDER BY h.name';
        Q.ParamByName('snippet').AsInteger := FSnippetID;
        Q.ParamByName('workspace').AsInteger := FUserID;
        Q.Open;
        FHosts.Clear;
        while not Q.Eof do
        begin
            I := FHosts.Items.AddObject(Format('%s (%s)', [Q.Fields[1].AsString,
                Q.Fields[2].AsString]), TObject(NativeInt(Q.Fields[0].AsLargeInt)));
            FHosts.Checked[I] := Q.Fields[3].AsInteger <> 0;
            Q.Next;
        end;
    finally
        FHosts.Items.EndUpdate;
        Q.Free;
    end;
end;

procedure TSnippetTargetsDialog.AddHost(Sender: TObject);
begin
    EditHostDetails(0);
end;

procedure TSnippetTargetsDialog.EditHost(Sender: TObject);
begin
    if SelectedHostID <> 0 then
        EditHostDetails(SelectedHostID);
end;

procedure TSnippetTargetsDialog.EditHostDetails(HostID: Int64);
var
    Values: array[0..5] of string;
    CheckedIDs: TArray<NativeInt>;
    I, Port: Integer;
    Q: TFDQuery;
    Conn: TFDConnection;
    DialogTitle: string;
    ValidateHost: TInputCloseQueryFunc;
begin
    Conn := FContext.DBConnection;
    try
        Values[3] := '22';
        DialogTitle := TUIStateLoader.GetMessage('Terminal.TargetAddHost');
        if HostID <> 0 then
        begin
            DialogTitle := TUIStateLoader.GetMessage('Terminal.TargetEditHost');
            Q := TFDQuery.Create(nil);
            try
                Q.Connection := Conn;
                Q.SQL.Text := 'SELECT name, hostname, env, port, username, notes FROM hosts ' +
                    'WHERE id = :id AND user_id = :workspace';
                Q.ParamByName('id').AsLargeInt := HostID;
                Q.ParamByName('workspace').AsInteger := FUserID;
                Q.Open;
                if Q.Eof then
                    raise Exception.Create(TUIStateLoader.GetMessage('Terminal.TargetHostMissing'));
                for I := Low(Values) to High(Values) do
                    Values[I] := Q.Fields[I].AsString;
            finally
                Q.Free;
            end;
        end;
        ValidateHost := function(const Pending: array of string): Boolean
            begin
                Result := (Trim(Pending[0]) <> '') and (Trim(Pending[1]) <> '') and
                    TryStrToInt(Trim(Pending[3]), Port) and (Port >= 1) and (Port <= 65535);
                if not Result then
                    FContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Terminal.TargetInvalidHost'));
            end;
        if not Vcl.Dialogs.InputQuery(DialogTitle, [TUIStateLoader.GetMessage('Terminal.TargetHostName'),
            TUIStateLoader.GetMessage('Terminal.TargetHostname'), TUIStateLoader.GetMessage('Terminal.TargetEnvironment'),
            TUIStateLoader.GetMessage('Terminal.TargetPort'), TUIStateLoader.GetMessage('Terminal.TargetUsername'),
            TUIStateLoader.GetMessage('Terminal.TargetHostNotes')], Values, ValidateHost) then
            Exit;
        for I := 0 to FHosts.Items.Count - 1 do
            if FHosts.Checked[I] then
                CheckedIDs := CheckedIDs + [NativeInt(FHosts.Items.Objects[I])];
        if HostID = 0 then
            Conn.ExecSQL('INSERT INTO hosts(user_id, name, hostname, env, port, username, notes) ' +
                'VALUES(?, ?, ?, ?, ?, ?, ?)', [FUserID, Trim(Values[0]), Trim(Values[1]), Trim(Values[2]),
                Port, Trim(Values[4]), Values[5]])
        else if Conn.ExecSQL('UPDATE hosts SET name = ?, hostname = ?, env = ?, port = ?, username = ?, ' +
            'notes = ?, updated_at = strftime(''%s'',''now'') WHERE id = ? AND user_id = ?',
            [Trim(Values[0]), Trim(Values[1]), Trim(Values[2]), Port, Trim(Values[4]), Values[5], HostID, FUserID]) <> 1 then
            raise Exception.Create(TUIStateLoader.GetMessage('Terminal.TargetHostMissing'));
        LoadHosts;
        for I := 0 to FHosts.Items.Count - 1 do
        begin
            FHosts.Checked[I] := False;
            if NativeInt(FHosts.Items.Objects[I]) = HostID then
                FHosts.ItemIndex := I;
            for var ID in CheckedIDs do
                if NativeInt(FHosts.Items.Objects[I]) = ID then
                    FHosts.Checked[I] := True;
        end;
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

function TSnippetTargetsDialog.SelectedHostID: Int64;
begin
    Result := 0;
    if FHosts.ItemIndex >= 0 then
        Result := NativeInt(FHosts.Items.Objects[FHosts.ItemIndex]);
end;

function TSnippetTargetsDialog.CreateInventoryDialog(const Key: string;
    Height: Integer): TSnippetTargetsDialog;
begin
    Result := TSnippetTargetsDialog.CreateNew(Self);
    try
        Result.FContext := FContext;
        Result.FUserID := FUserID;
        Result.FInventoryHostID := SelectedHostID;
        Result.Caption := TUIStateLoader.GetMessage('Terminal.' + Key) + ' - ' + FHosts.Items[FHosts.ItemIndex];
        Result.Position := poOwnerFormCenter;
        Result.BorderStyle := bsDialog;
        Result.ClientWidth := 520;
        Result.ClientHeight := Height;
        Result.AddButton('TargetCancel', 412, Height - 32, 96, nil, mrCancel);
    except
        Result.Free;
        raise;
    end;
end;

procedure TSnippetTargetsDialog.EditGroups(Sender: TObject);
var
    Dialog: TSnippetTargetsDialog;
begin
    if SelectedHostID = 0 then
        Exit;
    try
        Dialog := CreateInventoryDialog('TargetHostGroups', 232);
        try
            Dialog.FGroups := TCheckListBox.Create(Dialog);
            Dialog.FGroups.Parent := Dialog;
            Dialog.FGroups.SetBounds(12, 12, 496, 172);
            Dialog.LoadGroups;
            Dialog.AddButton('TargetAddGroup', 12, 200, 136, Dialog.AddGroup);
            Dialog.AddButton('TargetRenameGroup', 154, 200, 150, Dialog.RenameGroup);
            Dialog.AddButton('TargetSave', 310, 200, 96, Dialog.SaveGroups);
            Dialog.ShowModal;
        finally
            Dialog.Free;
        end;
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

procedure TSnippetTargetsDialog.LoadGroups;
var
    Q: TFDQuery;
    I: Integer;
begin
    Q := TFDQuery.Create(nil);
    FGroups.Items.BeginUpdate;
    try
        Q.Connection := FContext.DBConnection;
        Q.SQL.Text := 'SELECT g.id, g.name, EXISTS(SELECT 1 FROM host_group_links l ' +
            'WHERE l.group_id = g.id AND l.host_id = :host) FROM host_groups g ' +
            'WHERE g.user_id = :workspace ORDER BY g.name, g.id';
        Q.ParamByName('host').AsLargeInt := FInventoryHostID;
        Q.ParamByName('workspace').AsInteger := FUserID;
        Q.Open;
        FGroups.Clear;
        while not Q.Eof do
        begin
            I := FGroups.Items.AddObject(Q.Fields[1].AsString, TObject(NativeInt(Q.Fields[0].AsLargeInt)));
            FGroups.Checked[I] := Q.Fields[2].AsInteger <> 0;
            Q.Next;
        end;
    finally
        FGroups.Items.EndUpdate;
        Q.Free;
    end;
end;

procedure TSnippetTargetsDialog.AddGroup(Sender: TObject);
begin
    ChangeGroup(TButton(Sender).Caption, 0, '');
end;

procedure TSnippetTargetsDialog.RenameGroup(Sender: TObject);
var
    Index: Integer;
begin
    Index := FGroups.ItemIndex;
    if Index >= 0 then
        ChangeGroup(TButton(Sender).Caption, NativeInt(FGroups.Items.Objects[Index]), FGroups.Items[Index]);
end;

procedure TSnippetTargetsDialog.ChangeGroup(const DialogTitle: string; GroupID: Int64; const CurrentName: string);
var
    Conn: TFDConnection;
    Name: string;
    CheckedIDs: TArray<NativeInt>;
    I: Integer;
begin
    Name := CurrentName;
    if not InputQuery(DialogTitle, TUIStateLoader.GetMessage('Terminal.TargetGroupName'), Name) then
        Exit;
    Name := Trim(Name);
    if Name = '' then
    begin
        FContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Terminal.TargetGroupNameRequired'));
        Exit;
    end;
    for I := 0 to FGroups.Items.Count - 1 do
        if FGroups.Checked[I] then
            CheckedIDs := CheckedIDs + [NativeInt(FGroups.Items.Objects[I])];
    Conn := FContext.DBConnection;
    try
        if GroupID = 0 then
            Conn.ExecSQL('INSERT INTO host_groups(user_id, name) VALUES(?, ?)', [FUserID, Name])
        else if Conn.ExecSQL('UPDATE host_groups SET name = ? WHERE id = ? AND user_id = ?',
            [Name, GroupID, FUserID]) <> 1 then
            raise Exception.Create(TUIStateLoader.GetMessage('Terminal.TargetGroupMissing'));
        LoadGroups;
        for I := 0 to FGroups.Items.Count - 1 do
        begin
            FGroups.Checked[I] := False;
            if NativeInt(FGroups.Items.Objects[I]) = GroupID then
                FGroups.ItemIndex := I;
            for var ID in CheckedIDs do
                if NativeInt(FGroups.Items.Objects[I]) = ID then
                    FGroups.Checked[I] := True;
        end;
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

procedure TSnippetTargetsDialog.SaveGroups(Sender: TObject);
var
    Conn: TFDConnection;
    I: Integer;
begin
    Conn := FContext.DBConnection;
    try
        Conn.StartTransaction;
        try
            Conn.ExecSQL('DELETE FROM host_group_links WHERE host_id IN ' +
                '(SELECT id FROM hosts WHERE id = ? AND user_id = ?) AND group_id IN ' +
                '(SELECT id FROM host_groups WHERE user_id = ?)', [FInventoryHostID, FUserID, FUserID]);
            for I := 0 to FGroups.Items.Count - 1 do
                if FGroups.Checked[I] then
                    if Conn.ExecSQL('INSERT INTO host_group_links(host_id, group_id) ' +
                        'SELECT h.id, g.id FROM hosts h JOIN host_groups g ON g.user_id = h.user_id ' +
                        'WHERE h.id = ? AND g.id = ? AND h.user_id = ?',
                        [FInventoryHostID, Int64(NativeInt(FGroups.Items.Objects[I])), FUserID]) <> 1 then
                        raise Exception.Create(TUIStateLoader.GetMessage('Terminal.TargetGroupMissing'));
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

procedure TSnippetTargetsDialog.EditHostRules(Sender: TObject);
var
    Dialog: TSnippetTargetsDialog;
begin
    if SelectedHostID = 0 then
        Exit;
    try
        Dialog := CreateInventoryDialog('TargetHostRules', 150);
        try
            Dialog.AddPatternFields(12, 62);
            Dialog.AddButton('TargetSave', 310, 118, 96, Dialog.SaveHostRules);
            Dialog.LoadRules(True);
            Dialog.ShowModal;
        finally
            Dialog.Free;
        end;
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

procedure TSnippetTargetsDialog.LoadRules(ForHost: Boolean);
var
    Q: TFDQuery;
begin
    Q := TFDQuery.Create(nil);
    try
        Q.Connection := FContext.DBConnection;
        if ForHost then
        begin
            Q.SQL.Text := 'SELECT r.effect, r.title_pattern FROM host_window_rules r JOIN hosts h ON h.id = r.host_id ' +
                'WHERE h.id = :id AND h.user_id = :workspace AND r.notes = ''host-target-dialog''';
            Q.ParamByName('id').AsLargeInt := FInventoryHostID;
            Q.ParamByName('workspace').AsInteger := FUserID;
        end
        else
        begin
            Q.SQL.Text := 'SELECT effect, title_pattern, pattern_mode FROM snippet_window_rules ' +
                'WHERE snippet_id = :id AND notes = ''snippet-target-dialog''';
            Q.ParamByName('id').AsInteger := FSnippetID;
        end;
        Q.Open;
        while not Q.Eof do
        begin
            if Q.Fields[0].AsString = 'allow' then
            begin
                FAllow.Text := Q.Fields[1].AsString;
                if not ForHost then
                begin
                    FLoadedLiteral := Q.Fields[2].AsString = 'contains';
                    if FLoadedLiteral then
                        FLiteral.Text := FAllow.Text;
                end;
            end
            else
                FDeny.Text := Q.Fields[1].AsString;
            Q.Next;
        end;
    finally
        Q.Free;
    end;
end;

procedure TSnippetTargetsDialog.BuildPattern(Sender: TObject);
var
    Edit: TEdit;
    Pattern: string;
begin
    if TButton(Sender).Top < FDeny.Top then
        Edit := FAllow
    else
        Edit := FDeny;
    if TWindowDenyBuilderDialog.ExecuteSingle(Self, FContext, Edit.Text, Pattern) then
        Edit.Text := Pattern;
end;

function TSnippetTargetsDialog.ValidateRules: Boolean;
begin
    if Assigned(FMode) and (FMode.ItemIndex < 2) then
    begin
        Result := (FMode.ItemIndex = 0) or (Trim(FLiteral.Text) <> '');
        if not Result then
            FContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Terminal.TargetModeTitleHint'));
        Exit;
    end;
    Result := TRegexSafety.PatternIsValid(Trim(FAllow.Text)) and
        TRegexSafety.PatternIsValid(Trim(FDeny.Text));
    if not Result then
        FContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Terminal.TargetRuleError'));
end;

procedure TSnippetTargetsDialog.StoreRules(ForHost: Boolean);
var
    Conn: TFDConnection;

    procedure StoreRule(const Effect, Pattern: string);
    begin
        if Pattern = '' then
            Exit;
        if ForHost then
        begin
            if Conn.ExecSQL('INSERT INTO host_window_rules(host_id, effect, title_pattern, notes) ' +
                'SELECT id, ?, ?, ''host-target-dialog'' FROM hosts WHERE id = ? AND user_id = ?',
                [Effect, Pattern, FInventoryHostID, FUserID]) <> 1 then
                raise Exception.Create(TUIStateLoader.GetMessage('Terminal.TargetHostMissing'));
        end
        else
            Conn.ExecSQL('INSERT INTO snippet_window_rules(snippet_id, effect, title_pattern, pattern_mode, notes) ' +
                'VALUES(?, ?, ?, ?, ?)', [FSnippetID, Effect, Pattern, AllowPatternMode, SnippetTargetDialogRule]);
    end;

begin
    Conn := FContext.DBConnection;
    if ForHost then
        Conn.ExecSQL('DELETE FROM host_window_rules WHERE notes = ''host-target-dialog'' AND host_id IN ' +
            '(SELECT id FROM hosts WHERE id = ? AND user_id = ?)', [FInventoryHostID, FUserID])
    else
        Conn.ExecSQL('DELETE FROM snippet_window_rules WHERE snippet_id = ? AND notes = ''snippet-target-dialog''',
            [FSnippetID]);
    if not ForHost then
        case FMode.ItemIndex of
            0: Exit;
            1:
                begin
                    StoreRule('allow', Trim(FLiteral.Text));
                    Exit;
                end;
        end;
    StoreRule('allow', Trim(FAllow.Text));
    StoreRule('deny', Trim(FDeny.Text));
end;

procedure TSnippetTargetsDialog.SaveHostRules(Sender: TObject);
var
    Conn: TFDConnection;
begin
    if not ValidateRules then
        Exit;
    Conn := FContext.DBConnection;
    try
        Conn.StartTransaction;
        try
            StoreRules(True);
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

procedure TSnippetTargetsDialog.Save(Sender: TObject);
var
    Conn: TFDConnection;
    I: Integer;
begin
    if not ValidateRules then
        Exit;
    Conn := FContext.DBConnection;
    try
        Conn.StartTransaction;
        try
            Conn.ExecSQL('DELETE FROM snippet_hosts WHERE snippet_id = ?', [FSnippetID]);
            for I := 0 to FHosts.Items.Count - 1 do
                if FHosts.Checked[I] then
                    Conn.ExecSQL('INSERT INTO snippet_hosts(snippet_id, host_id) VALUES(?, ?)',
                        [FSnippetID, Int64(NativeInt(FHosts.Items.Objects[I]))]);
            StoreRules(False);
            if FMetadataChanged then
                StoreMetadata;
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
