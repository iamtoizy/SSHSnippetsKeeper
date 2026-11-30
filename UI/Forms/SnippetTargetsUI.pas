unit SnippetTargetsUI;

interface

uses
    Core.Interfaces.App,
    System.Classes,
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
        procedure LoadHosts;
        procedure AddHost(Sender: TObject);
        procedure BuildPattern(Sender: TObject);
        procedure Save(Sender: TObject);
    public
        class procedure Execute(Owner: TComponent; const Context: IAppContext;
            UserID, SnippetID: Integer); static;
    end;

implementation

uses
    Common.Localization,
    Common.RegexSafety,
    FireDAC.Comp.Client,
    System.SysUtils,
    Vcl.Controls,
    Vcl.Dialogs,
    WindowDenyBuilderUI;

class procedure TSnippetTargetsDialog.Execute(Owner: TComponent;
    const Context: IAppContext; UserID, SnippetID: Integer);
var
    Dialog: TSnippetTargetsDialog;
    Q: TFDQuery;

    procedure Button(const Key: string; X, Y, W: Integer; Click: TNotifyEvent;
        Modal: Integer = mrNone);
    var
        B: TButton;
    begin
        B := TButton.Create(Dialog);
        B.Parent := Dialog;
        B.SetBounds(X, Y, W, 28);
        B.Caption := TUIStateLoader.GetMessage('Terminal.' + Key);
        B.OnClick := Click;
        B.Tag := Y;
        B.ModalResult := Modal;
        B.Cancel := Modal = mrCancel;
    end;

    function PatternEdit(const Key: string; Y: Integer): TEdit;
    var
        L: TLabel;
    begin
        L := TLabel.Create(Dialog);
        L.Parent := Dialog;
        L.SetBounds(12, Y, 420, 18);
        L.Caption := TUIStateLoader.GetMessage('Terminal.' + Key);
        Result := TEdit.Create(Dialog);
        Result.Parent := Dialog;
        Result.SetBounds(12, Y + 20, 382, 24);
        L.FocusControl := Result;
    end;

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
        Dialog.ClientHeight := 330;
        Dialog.FHosts := TCheckListBox.Create(Dialog);
        Dialog.FHosts.Parent := Dialog;
        Dialog.FHosts.SetBounds(12, 12, 496, 138);
        Dialog.LoadHosts;
        Button('TargetAddHost', 12, 158, 180, Dialog.AddHost);
        Dialog.FAllow := PatternEdit('TargetAllowPattern', 194);
        Dialog.FDeny := PatternEdit('TargetDenyPattern', 244);
        Button('TargetBuild', 400, 213, 108, Dialog.BuildPattern);
        Button('TargetBuild', 400, 263, 108, Dialog.BuildPattern);
        Button('TargetSave', 310, 298, 96, Dialog.Save);
        Button('TargetCancel', 412, 298, 96, nil, mrCancel);
        Q := TFDQuery.Create(nil);
        try
            Q.Connection := Context.DBConnection;
            Q.SQL.Text := 'SELECT effect, title_pattern FROM snippet_window_rules ' +
                'WHERE snippet_id = :id AND notes = ''snippet-target-dialog''';
            Q.ParamByName('id').AsInteger := SnippetID;
            Q.Open;
            while not Q.Eof do
            begin
                if Q.Fields[0].AsString = 'allow' then
                    Dialog.FAllow.Text := Q.Fields[1].AsString
                else
                    Dialog.FDeny.Text := Q.Fields[1].AsString;
                Q.Next;
            end;
        finally
            Q.Free;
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
var
    Values: array[0..4] of string;
    CheckedIDs: TArray<NativeInt>;
    I, Port: Integer;
begin
    Values[3] := '22';
    if not InputQuery(Caption, [TUIStateLoader.GetMessage('Terminal.TargetHostName'),
        TUIStateLoader.GetMessage('Terminal.TargetHostname'), TUIStateLoader.GetMessage('Terminal.TargetEnvironment'),
        TUIStateLoader.GetMessage('Terminal.TargetPort'), TUIStateLoader.GetMessage('Terminal.TargetUsername')],
        Values) then
        Exit;
    if (Trim(Values[0]) = '') or (Trim(Values[1]) = '') or
        not TryStrToInt(Values[3], Port) or (Port < 1) or (Port > 65535) then
    begin
        FContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Terminal.TargetInvalidHost'));
        Exit;
    end;
    for I := 0 to FHosts.Items.Count - 1 do
        if FHosts.Checked[I] then
            CheckedIDs := CheckedIDs + [NativeInt(FHosts.Items.Objects[I])];
    try
        FContext.DBConnection.ExecSQL('INSERT INTO hosts(user_id, name, hostname, env, port, username) ' +
            'VALUES(?, ?, ?, ?, ?, ?)', [FUserID, Trim(Values[0]), Trim(Values[1]), Trim(Values[2]), Port, Trim(Values[4])]);
        LoadHosts;
        for I := 0 to FHosts.Items.Count - 1 do
        begin
            FHosts.Checked[I] := False;
            for var ID in CheckedIDs do
                if NativeInt(FHosts.Items.Objects[I]) = ID then
                    FHosts.Checked[I] := True;
        end;
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(E.Message);
    end;
end;

procedure TSnippetTargetsDialog.BuildPattern(Sender: TObject);
var
    Edit: TEdit;
    Pattern: string;
begin
    if TButton(Sender).Tag = 213 then
        Edit := FAllow
    else
        Edit := FDeny;
    if TWindowDenyBuilderDialog.ExecuteSingle(Self, FContext, Edit.Text, Pattern) then
        Edit.Text := Pattern;
end;

procedure TSnippetTargetsDialog.Save(Sender: TObject);
var
    Conn: TFDConnection;
    I: Integer;

    procedure StoreRule(const Effect, Pattern: string);
    begin
        if Pattern <> '' then
            Conn.ExecSQL('INSERT INTO snippet_window_rules(snippet_id, effect, title_pattern, notes) ' +
                'VALUES(?, ?, ?, ''snippet-target-dialog'')', [FSnippetID, Effect, Pattern]);
    end;

begin
    if not TRegexSafety.PatternIsValid(Trim(FAllow.Text)) or
        not TRegexSafety.PatternIsValid(Trim(FDeny.Text)) then
    begin
        FContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Terminal.TargetRuleError'));
        Exit;
    end;
    Conn := FContext.DBConnection;
    try
        Conn.StartTransaction;
        try
            Conn.ExecSQL('DELETE FROM snippet_hosts WHERE snippet_id = ?', [FSnippetID]);
            for I := 0 to FHosts.Items.Count - 1 do
                if FHosts.Checked[I] then
                    Conn.ExecSQL('INSERT INTO snippet_hosts(snippet_id, host_id) VALUES(?, ?)',
                        [FSnippetID, Int64(NativeInt(FHosts.Items.Objects[I]))]);
            Conn.ExecSQL('DELETE FROM snippet_window_rules WHERE snippet_id = ? AND notes = ''snippet-target-dialog''',
                [FSnippetID]);
            StoreRule('allow', Trim(FAllow.Text));
            StoreRule('deny', Trim(FDeny.Text));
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
