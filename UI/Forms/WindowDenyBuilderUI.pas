unit WindowDenyBuilderUI;

interface

uses
    BaseFormUI,
    Common.TitlePattern,
    Core.Interfaces.App,
    Core.Interfaces.Settings,
    System.Classes,
    System.SysUtils,
    UI.ListViewColumnSizing,
    Vcl.ComCtrls,
    Vcl.Controls,
    Vcl.ExtCtrls,
    Vcl.Forms,
    Vcl.Graphics,
    Vcl.StdCtrls, Vcl.Mask
    ;

type
    // Конструктор правил глобального запрета ввода: собирает regex
    // заголовка окна из текстовых режимов без ручного написания
    // выражений. Живое превью показывает, какие из открытых окон
    // правило запретит; двойной клик по окну подставляет его заголовок
    TTargetTitleRule = record
        Rule: TGlobalTitleDenyRule;
        Deny: Boolean;
    end;

    TWindowDenyBuilderDialog = class(TBaseForm)
        lblTitle: TLabel;
        pList: TPanel;
        lvRules: TListView;
        pListButtons: TPanel;
        bAdd: TButton;
        bDelete: TButton;
        pEditor: TPanel;
        leName: TLabeledEdit;
        lblMode: TLabel;
        cbMode: TComboBox;
        bCapture: TButton;
        leText: TLabeledEdit;
        chkCase: TCheckBox;
        chkEnabled: TCheckBox;
        lePattern: TLabeledEdit;
        lbHint: TLabel;
        pTemplates: TPanel;
        cbTemplates: TComboBox;
        bSaveTemplate: TButton;
        bRenameTemplate: TButton;
        bDeleteTemplate: TButton;
        pPreview: TPanel;
        lvPreview: TListView;
        lbPreviewEmpty: TLabel;
        pBottom: TPanel;
        bImport: TButton;
        bExport: TButton;
        bOK: TButton;
        bCancel: TButton;
        procedure bAddClick(Sender: TObject);
        procedure bCaptureClick(Sender: TObject);
        procedure bDeleteClick(Sender: TObject);
        procedure bSaveTemplateClick(Sender: TObject);
        procedure bRenameTemplateClick(Sender: TObject);
        procedure bDeleteTemplateClick(Sender: TObject);
        procedure cbTemplatesChange(Sender: TObject);
        procedure cbModeChange(Sender: TObject);
        procedure chkCaseClick(Sender: TObject);
        procedure chkEnabledClick(Sender: TObject);
        procedure leNameChange(Sender: TObject);
        procedure leTextChange(Sender: TObject);
        procedure lvPreviewDblClick(Sender: TObject);
        procedure lvRulesSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
        procedure bOKClick(Sender: TObject);
        procedure bImportClick(Sender: TObject);
        procedure bExportClick(Sender: TObject);
    private
        FRules: TArray<TGlobalTitleDenyRule>;
        FSingleMode: Boolean;
        FEditingIndex: Integer;
        FUpdating: Boolean;
        FColFitter: TListViewColumnFitter;
        FDirty: Boolean;
        FActiveTemplateName: string;
        FRuleListTitleKey: string;
        FDenies: TArray<Boolean>;
        FEffect: TComboBox;
        function EffectText(AIndex: Integer): string;
        function CurrentMode: TTitlePatternMode;
        function CurrentPattern: string;
        function RuleDisplayName(const ARule: TGlobalTitleDenyRule): string;
        function IsValidRegex(const APattern: string): Boolean;
        procedure LoadRuleToEditor(const ARule: TGlobalTitleDenyRule);
        procedure WriteEditorToRule(AIndex: Integer);
        procedure UpdateRuleRow(AIndex: Integer);
        procedure RebuildRuleList;
        procedure EditorChanged;
        procedure RefreshGenerated;
        procedure RefreshPreview;
        procedure MarkDirty;
        procedure ResetEditor;
        procedure LoadTemplatesCombo(const ACurrentRules: TArray<TGlobalTitleDenyRule>);
        procedure UpdateTemplateButtons;
        function SelectedTemplateIndex: Integer;
        function HasUnsavedChanges: Boolean;
        function PromptSaveTemplate: Boolean;
        procedure ApplyTemplate(const AName: string);
        procedure SaveActiveTemplateName;
        class function RunDialog(AOwner: TComponent; AppContext: IAppContext;
            ASingleMode: Boolean; const APattern: string;
            var ARules: TArray<TGlobalTitleDenyRule>;
            out ANewPattern: string; var ADenies: TArray<Boolean>;
            const ARuleListTitleKey: string = ''): Boolean;
    public
        class function ExecuteRuleList(AOwner: TComponent; AppContext: IAppContext;
            var ARules: TArray<TTargetTitleRule>): Boolean;
        // Редактирование всего deny-набора (раздел настроек)
        class function Execute(AOwner: TComponent; AppContext: IAppContext;
            var ARules: TArray<TGlobalTitleDenyRule>): Boolean;
        // Построение одного выражения (кнопка «построить» в диалоге профиля)
        class function ExecuteSingle(AOwner: TComponent; AppContext: IAppContext;
            const APattern: string; out ANewPattern: string): Boolean;
    end;

implementation

uses
    Common.Localization,
    Common.RegexSafety,
    DenyPolicyService,
    ProcessProfile,
    System.IOUtils,
    Vcl.Dialogs,
    WindowMonitor
    ;

{$R *.dfm}

const
    MODE_KEY_NAMES: array[TTitlePatternMode] of string = (
        'Settings.DenyRulesModeContains',
        'Settings.DenyRulesModeStartsWith',
        'Settings.DenyRulesModeEndsWith',
        'Settings.DenyRulesModeExact',
        'Settings.DenyRulesModeWildcard',
        'Settings.DenyRulesModeRegex');

class function TWindowDenyBuilderDialog.Execute(AOwner: TComponent;
    AppContext: IAppContext; var ARules: TArray<TGlobalTitleDenyRule>): Boolean;
var
    NewPattern: string;
    Denies: TArray<Boolean>;
begin
    Result := RunDialog(AOwner, AppContext, False, '', ARules, NewPattern, Denies);
end;

class function TWindowDenyBuilderDialog.ExecuteSingle(AOwner: TComponent;
    AppContext: IAppContext; const APattern: string;
    out ANewPattern: string): Boolean;
var
    Rules: TArray<TGlobalTitleDenyRule>;
    Denies: TArray<Boolean>;
begin
    Result := RunDialog(AOwner, AppContext, True, APattern, Rules, ANewPattern, Denies);
end;

class function TWindowDenyBuilderDialog.ExecuteRuleList(AOwner: TComponent;
    AppContext: IAppContext; var ARules: TArray<TTargetTitleRule>): Boolean;
var
    NewPattern: string;
    Rules: TArray<TGlobalTitleDenyRule>;
    Denies: TArray<Boolean>;
    I: Integer;
begin
    SetLength(Rules, Length(ARules));
    SetLength(Denies, Length(ARules));
    for I := 0 to High(ARules) do
    begin
        Rules[I] := ARules[I].Rule;
        Denies[I] := ARules[I].Deny;
    end;
    Result := RunDialog(AOwner, AppContext, False, '', Rules, NewPattern, Denies, 'Terminal.TargetSetEdit');
    if Result then
    begin
        SetLength(ARules, Length(Rules));
        for I := 0 to High(Rules) do
        begin
            ARules[I].Rule := Rules[I];
            ARules[I].Deny := Denies[I];
        end;
    end;
end;

class function TWindowDenyBuilderDialog.RunDialog(AOwner: TComponent; AppContext: IAppContext;
    ASingleMode: Boolean; const APattern: string;
    var ARules: TArray<TGlobalTitleDenyRule>;
    out ANewPattern: string; var ADenies: TArray<Boolean>; const ARuleListTitleKey: string): Boolean;
var
    Instance: TWindowDenyBuilderDialog;
    Mode: TTitlePatternMode;
    NextTop: Integer;
    Col: TListColumn;
    L: TLabel;
begin
    Result := False;
    ANewPattern := '';

    Instance := TWindowDenyBuilderDialog.Create(AOwner);
    try
        Instance.Initialize(AppContext);
        Instance.FSingleMode := ASingleMode;
        Instance.FRuleListTitleKey := ARuleListTitleKey;
        Instance.FEditingIndex := -1;
        Instance.FDirty := False;
        Instance.FColFitter := TListViewColumnFitter.Create(Instance, Instance.lvPreview);

        if ASingleMode then
            Instance.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesSingleTitle')
        else if ARuleListTitleKey <> '' then
            Instance.Caption := TUIStateLoader.GetMessage(ARuleListTitleKey)
        else
            Instance.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesTitle');
        Instance.lblTitle.Caption := Instance.Caption;
        Instance.pTemplates.Visible := not ASingleMode and (ARuleListTitleKey = '');
        Instance.pList.Visible := not ASingleMode;
        Instance.bImport.Visible := Instance.pTemplates.Visible;
        Instance.bExport.Visible := Instance.pTemplates.Visible;

        if ARuleListTitleKey <> '' then
        begin
            Instance.FDenies := Copy(ADenies, 0, Length(ADenies));
            L := TLabel.Create(Instance);
            L.Parent := Instance.pEditor;
            L.Caption := TUIStateLoader.GetMessage('Terminal.TargetSetAction');
            L.Left := Instance.bCapture.Left;
            L.Top := Instance.lblMode.Top;
            Instance.bCapture.Visible := False;
            Instance.FEffect := TComboBox.Create(Instance);
            Instance.FEffect.Parent := Instance.pEditor;
            Instance.FEffect.Style := csDropDownList;
            Instance.FEffect.SetBounds(L.Left, Instance.cbMode.Top, Instance.ScaleValue(250), Instance.cbMode.Height);
            Instance.FEffect.Items.Add(TUIStateLoader.GetMessage('Terminal.TargetSetAllowRules'));
            Instance.FEffect.Items.Add(TUIStateLoader.GetMessage('Terminal.TargetSetDenyRules'));
            Instance.FEffect.ItemIndex := 0;
            Instance.FEffect.OnChange := Instance.cbModeChange;
            L.FocusControl := Instance.FEffect;
            Instance.lvRules.Columns[0].Width := Instance.ScaleValue(110);
            Instance.lvRules.Columns[1].Width := Instance.ScaleValue(185);
            Col := Instance.lvRules.Columns.Add;
            Col.Caption := L.Caption;
            Col.Width := Instance.ScaleValue(140);
        end;

        NextTop := Instance.lblTitle.Top + Instance.lblTitle.Height + Instance.ScaleValue(5);
        if Instance.pTemplates.Visible then
        begin
            Instance.pTemplates.Top := NextTop;
            Inc(NextTop, Instance.pTemplates.Height);
        end;
        if Instance.pList.Visible then
        begin
            Instance.pList.Top := NextTop;
            Inc(NextTop, Instance.pList.Height);
        end;
        Instance.pEditor.Top := NextTop;
        Instance.pPreview.Top := NextTop + Instance.pEditor.Height + Instance.ScaleValue(4);
        Instance.ClientHeight := Instance.pPreview.Top + Instance.pPreview.Height + Instance.pBottom.Height;

        Instance.leName.EditLabel.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesName');
        Instance.lblMode.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesMode');
        for Mode := Low(TTitlePatternMode) to High(TTitlePatternMode) do
            Instance.cbMode.Items.Add(TUIStateLoader.GetMessage(MODE_KEY_NAMES[Mode]));
        Instance.cbMode.ItemIndex := 0;
        Instance.bCapture.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesCapture');
        Instance.leText.EditLabel.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesText');
        Instance.chkCase.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesCase');
        Instance.chkEnabled.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesEnabled');
        Instance.chkEnabled.Checked := True;
        Instance.lePattern.EditLabel.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesGenerated');
        Instance.lbHint.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesCaptureHint');
        Instance.bAdd.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesAdd');
        Instance.bDelete.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesDelete');
        Instance.lvRules.Columns[0].Caption := TUIStateLoader.GetMessage('Settings.DenyRulesColName');
        Instance.lvRules.Columns[1].Caption := TUIStateLoader.GetMessage('Settings.DenyRulesColPattern');
        Instance.lvRules.Columns[2].Caption := TUIStateLoader.GetMessage('Settings.DenyRulesColEnabled');
        Instance.lvPreview.Columns[0].Caption := TUIStateLoader.GetMessage('Settings.DenyRulesPreviewColTitle');
        Instance.lvPreview.Columns[1].Caption := TUIStateLoader.GetMessage('Settings.DenyRulesPreviewColStatus');
        Instance.bSaveTemplate.Caption := TUIStateLoader.GetMessage('Settings.DenySetsSaveBtn');
        Instance.bSaveTemplate.ShowHint := True;
        Instance.bSaveTemplate.Hint := TUIStateLoader.GetMessage('Settings.DenySetsSaveHint');
        Instance.bRenameTemplate.ShowHint := True;
        Instance.bRenameTemplate.Hint := TUIStateLoader.GetMessage('Settings.DenySetsRenameHint');
        Instance.bDeleteTemplate.ShowHint := True;
        Instance.bDeleteTemplate.Hint := TUIStateLoader.GetMessage('Settings.DenySetsDeleteHint');
        Instance.bOK.Caption := TUIStateLoader.GetMessage('Common.OK');
        Instance.bCancel.Caption := TUIStateLoader.GetMessage('Common.Cancel');
        Instance.bImport.Caption := TUIStateLoader.GetMessage('Settings.DenySetsImportBtn');
        Instance.bExport.Caption := TUIStateLoader.GetMessage('Settings.DenySetsExportBtn');

        if ASingleMode then
            Instance.leText.Text := APattern
        else
        begin
            Instance.FRules := Copy(ARules, 0, Length(ARules));
            if ARuleListTitleKey = '' then
                Instance.LoadTemplatesCombo(ARules);
            Instance.RebuildRuleList;
            if Length(Instance.FRules) > 0 then
                Instance.lvRules.ItemIndex := 0;
        end;

        Instance.UpdateTemplateButtons;

        Instance.RefreshGenerated;
        Instance.RefreshPreview;

        Instance.WarmUpPaint;
        Instance.PrepareGuardedShow;

        if Instance.ShowModal = mrOk then
        begin
            if ASingleMode then
                ANewPattern := Instance.CurrentPattern
            else
            begin
                ARules := Instance.FRules;
                ADenies := Instance.FDenies;
                // Запоминаем, какой шаблон был активен при закрытии: при
                // следующем открытии диалога комбо подсветит его
                if ARuleListTitleKey = '' then
                    Instance.SaveActiveTemplateName;
            end;
            Result := True;
        end;
    finally
        Instance.Free;
    end;
end;

function TWindowDenyBuilderDialog.CurrentMode: TTitlePatternMode;
begin
    if cbMode.ItemIndex < 0 then
        Exit(pmContains);
    Result := TTitlePatternMode(cbMode.ItemIndex);
end;

function TWindowDenyBuilderDialog.CurrentPattern: string;
begin
    Result := TTitlePattern.Build(Trim(leText.Text), CurrentMode);
end;

function TWindowDenyBuilderDialog.RuleDisplayName(const ARule: TGlobalTitleDenyRule): string;
begin
    if Trim(ARule.Name) = '' then
        Result := TUIStateLoader.GetMessage('Settings.DenyRulesUnnamed')
    else
        Result := Trim(ARule.Name);
end;

function TWindowDenyBuilderDialog.IsValidRegex(const APattern: string): Boolean;
begin
    Result := TRegexSafety.PatternIsValid(APattern);
end;

function TWindowDenyBuilderDialog.EffectText(AIndex: Integer): string;
begin
    Result := FEffect.Items[Ord(FDenies[AIndex])];
end;

procedure TWindowDenyBuilderDialog.ResetEditor;
begin
    // Редактор без выбранного правила: пустые поля, дефолтный режим.
    // Иначе превью строит синтетическое правило из текста, оставшегося
    // от предыдущего правила, и показывает ложную блокировку окон
    FUpdating := True;
    try
        leName.Clear;
        leText.Clear;
        cbMode.ItemIndex := Ord(pmContains);
        chkCase.Checked := False;
        chkEnabled.Checked := True;
        if Assigned(FEffect) then
            FEffect.ItemIndex := 0;
    finally
        FUpdating := False;
    end;
    RefreshGenerated;
    RefreshPreview;
end;

procedure TWindowDenyBuilderDialog.LoadRuleToEditor(const ARule: TGlobalTitleDenyRule);
begin
    FUpdating := True;
    try
        leName.Text := ARule.Name;
        cbMode.ItemIndex := Ord(pmRegex);
        leText.Text := ARule.Pattern;
        chkCase.Checked := ARule.CaseSensitive;
        chkEnabled.Checked := ARule.Enabled;
        if Assigned(FEffect) then
            FEffect.ItemIndex := Ord(FDenies[FEditingIndex]);
    finally
        FUpdating := False;
    end;
    RefreshGenerated;
    RefreshPreview;
end;

procedure TWindowDenyBuilderDialog.WriteEditorToRule(AIndex: Integer);
var
    Rule: TGlobalTitleDenyRule;
begin
    if (AIndex < 0) or (AIndex > High(FRules)) then
        Exit;

    Rule := FRules[AIndex];
    Rule.Name := Trim(leName.Text);
    Rule.Pattern := CurrentPattern;
    Rule.CaseSensitive := chkCase.Checked;
    Rule.Enabled := chkEnabled.Checked;
    FRules[AIndex] := Rule;
    if Assigned(FEffect) then
        FDenies[AIndex] := FEffect.ItemIndex = 1;
end;

procedure TWindowDenyBuilderDialog.UpdateRuleRow(AIndex: Integer);
var
    Item: TListItem;
begin
    if (AIndex < 0) or (AIndex > High(FRules)) or (AIndex >= lvRules.Items.Count) then
        Exit;

    Item := lvRules.Items[AIndex];
    Item.Caption := RuleDisplayName(FRules[AIndex]);
    Item.SubItems.BeginUpdate;
    try
        if Item.SubItems.Count > 0 then
            Item.SubItems[0] := FRules[AIndex].Pattern;
        if Item.SubItems.Count > 1 then
        begin
            if FRules[AIndex].Enabled then
                Item.SubItems[1] := TUIStateLoader.GetMessage('Settings.DenyRulesOn')
            else
                Item.SubItems[1] := TUIStateLoader.GetMessage('Settings.DenyRulesOff');
        end;
        if Assigned(FEffect) then
            Item.SubItems[2] := EffectText(AIndex);
    finally
        Item.SubItems.EndUpdate;
    end;
end;

procedure TWindowDenyBuilderDialog.RebuildRuleList;
var
    I: Integer;
    Item: TListItem;
begin
    lvRules.Items.BeginUpdate;
    try
        lvRules.Items.Clear;
        for I := 0 to High(FRules) do
        begin
            Item := lvRules.Items.Add;
            Item.Caption := RuleDisplayName(FRules[I]);
            Item.SubItems.Add(FRules[I].Pattern);
            if FRules[I].Enabled then
                Item.SubItems.Add(TUIStateLoader.GetMessage('Settings.DenyRulesOn'))
            else
                Item.SubItems.Add(TUIStateLoader.GetMessage('Settings.DenyRulesOff'));
            if Assigned(FEffect) then
                Item.SubItems.Add(EffectText(I));
        end;
    finally
        lvRules.Items.EndUpdate;
    end;
end;

procedure TWindowDenyBuilderDialog.EditorChanged;
begin
    if FUpdating then
        Exit;

    // Живая привязка редактора к выбранному правилу списка - до превью,
    // иначе превью увидит устаревшее состояние набора (выражение и галка)
    if (FEditingIndex >= 0) and (FEditingIndex <= High(FRules)) then
    begin
        WriteEditorToRule(FEditingIndex);
        UpdateRuleRow(FEditingIndex);
    end;

    MarkDirty;
    RefreshGenerated;
    RefreshPreview;
end;

procedure TWindowDenyBuilderDialog.MarkDirty;
begin
    FDirty := True;
end;

procedure TWindowDenyBuilderDialog.RefreshGenerated;
var
    Pattern: string;
begin
    Pattern := CurrentPattern;
    lePattern.Text := Pattern;

    // Битый regex подсвечивается красным ещё на вводе: валидация по OK
    // не должна быть первым местом, где это видно
    if IsValidRegex(Pattern) then
        lePattern.Font.Color := clWindowText
    else
        lePattern.Font.Color := clRed;
end;

procedure TWindowDenyBuilderDialog.RefreshPreview;
var
    Raw: TArray<TWindowMonitorInfo>;
    Info: TWindowMonitorInfo;
    EvaluateRules: TArray<TGlobalTitleDenyRule>;
    MatchedRule: string;
    Item: TListItem;
    StatusText: string;
    Matched: Boolean;
begin
    lvPreview.Items.BeginUpdate;
    try
        lvPreview.Items.Clear;

        if Assigned(GWinMonitor) then
            Raw := GWinMonitor.GetVisibleWindowsInfo
        else
            Raw := nil;

        if (not FSingleMode) and (Length(FRules) > 0) then
        begin
            // Полный режим: превью показывает фактическое поведение набора -
            // выключенное правило сразу перестаёт блокировать окна
            EvaluateRules := FRules;
        end
        else
        begin
            SetLength(EvaluateRules, 1);
            EvaluateRules[0] := Default(TGlobalTitleDenyRule);
            EvaluateRules[0].Pattern := CurrentPattern;
            EvaluateRules[0].CaseSensitive := chkCase.Checked;
            EvaluateRules[0].Enabled := True;
        end;

        for Info in Raw do
        begin
            Matched := TProcessProfile.EvaluateGlobalDeny(Info.WindowTitle, EvaluateRules, MatchedRule);
            if FSingleMode or (FRuleListTitleKey <> '') then
            begin
                if Matched then
                    StatusText := TUIStateLoader.GetMessage('Settings.DenyRulesPreviewMatch')
                else
                    StatusText := TUIStateLoader.GetMessage('Settings.DenyRulesPreviewNoMatch');
            end
            else if Matched then
                StatusText := TUIStateLoader.GetMessage('Settings.DenyRulesPreviewBlocked')
            else
                StatusText := TUIStateLoader.GetMessage('Settings.DenyRulesPreviewPass');

            Item := lvPreview.Items.Add;
            Item.Caption := Info.WindowTitle;
            Item.SubItems.Add(StatusText);
        end;
    finally
        lvPreview.Items.EndUpdate;
    end;

    // Автоподбор ширин: колонки по содержимому, последняя до края,
    // без горизонтальной прокрутки
    FColFitter.Fit;

    lbPreviewEmpty.Visible := Length(Raw) = 0;
    if lbPreviewEmpty.Visible then
        lbPreviewEmpty.Caption := TUIStateLoader.GetMessage('Settings.DenyRulesPreviewNoWindows');
end;

procedure TWindowDenyBuilderDialog.leNameChange(Sender: TObject);
begin
    EditorChanged;
end;

procedure TWindowDenyBuilderDialog.leTextChange(Sender: TObject);
begin
    EditorChanged;
end;

procedure TWindowDenyBuilderDialog.cbModeChange(Sender: TObject);
begin
    EditorChanged;
end;

procedure TWindowDenyBuilderDialog.chkCaseClick(Sender: TObject);
begin
    EditorChanged;
end;

procedure TWindowDenyBuilderDialog.chkEnabledClick(Sender: TObject);
begin
    EditorChanged;
end;

procedure TWindowDenyBuilderDialog.lvRulesSelectItem(Sender: TObject;
    Item: TListItem; Selected: Boolean);
begin
    if (not Selected) or FUpdating then
        Exit;
    if (Item.Index < 0) or (Item.Index > High(FRules)) then
        Exit;

    FEditingIndex := Item.Index;
    LoadRuleToEditor(FRules[Item.Index]);
end;

procedure TWindowDenyBuilderDialog.bAddClick(Sender: TObject);
var
    Rule: TGlobalTitleDenyRule;
    NewIndex: Integer;
begin
    if Assigned(FEffect) and ((FEditingIndex >= 0) or (Trim(leText.Text) = '')) then
    begin
        Rule := Default(TGlobalTitleDenyRule);
        Rule.Enabled := True;
        NewIndex := Length(FRules);
        FRules := FRules + [Rule];
        FDenies := FDenies + [False];
        FUpdating := True;
        try
            RebuildRuleList;
            lvRules.ItemIndex := NewIndex;
        finally
            FUpdating := False;
        end;
        FEditingIndex := NewIndex;
        ResetEditor;
        leText.SetFocus;
        MarkDirty;
        Exit;
    end;
    if Trim(leText.Text) = '' then
    begin
        MessagesHandler.ShowError(TUIStateLoader.GetMessage('Settings.DenyRulesEmptyText'));
        leText.SetFocus;
        Exit;
    end;

    if not IsValidRegex(CurrentPattern) then
    begin
        MessagesHandler.ShowError(TUIStateLoader.GetMessage('Settings.ApplicationsProfileInvalidRegex', [CurrentPattern]));
        leText.SetFocus;
        Exit;
    end;

    Rule := Default(TGlobalTitleDenyRule);
    Rule.Name := Trim(leName.Text);
    Rule.Pattern := CurrentPattern;
    Rule.CaseSensitive := chkCase.Checked;
    Rule.Enabled := chkEnabled.Checked;

    NewIndex := Length(FRules);
    SetLength(FRules, NewIndex + 1);
    FRules[NewIndex] := Rule;
    if Assigned(FEffect) then
        FDenies := FDenies + [FEffect.ItemIndex = 1];

    FUpdating := True;
    try
        RebuildRuleList;
        lvRules.ItemIndex := NewIndex;
    finally
        FUpdating := False;
    end;
    FEditingIndex := NewIndex;
    MarkDirty;
end;

procedure TWindowDenyBuilderDialog.bDeleteClick(Sender: TObject);
var
    Index, I: Integer;
begin
    if lvRules.ItemIndex >= 0 then
        Index := lvRules.ItemIndex
    else if FEditingIndex <= High(FRules) then
        Index := FEditingIndex
    else
        Index := -1;

    if (Index < 0) or (Index > High(FRules)) then
        Exit;

    for I := Index to High(FRules) - 1 do
        FRules[I] := FRules[I + 1];
    SetLength(FRules, Length(FRules) - 1);
    if Assigned(FEffect) then
        Delete(FDenies, Index, 1);

    FEditingIndex := -1;
    RebuildRuleList;
    MarkDirty;

    // После удаления правила ничего не выбрано: пустой редактор, иначе
    // превью блокирует окна по тексту удалённого правила
    if (Length(FRules) = 0) or Assigned(FEffect) then
        ResetEditor
    else
    begin
        RefreshGenerated;
        RefreshPreview;
    end;
end;

procedure TWindowDenyBuilderDialog.bCaptureClick(Sender: TObject);
begin
    RefreshPreview;
end;

procedure TWindowDenyBuilderDialog.LoadTemplatesCombo(
    const ACurrentRules: TArray<TGlobalTitleDenyRule>);
var
    Setts: TAppSettings;
    I, SelIdx: Integer;
begin
    // Подсветка активного шаблона по совпадению правил с текущим набором
    // (ARules - источник истины), а не по имени из настроек: набор мог быть
    // отредактирован вручную и ни с каким шаблоном не совпадать - тогда
    // комбо остаётся на «Ничего не запрещено» (SelIdx := 0)
    cbTemplates.Items.BeginUpdate;
    try
        cbTemplates.Clear;
        cbTemplates.Items.AddObject(
            TUIStateLoader.GetMessage('Settings.DenySetsEmptyItem'), TObject(0));
        Setts := AppContext.SettingsManager.Data;
        SelIdx := 0;
        for I := 0 to High(Setts.DenyRuleSets) do
        begin
            cbTemplates.Items.AddObject(Setts.DenyRuleSets[I].Name,
                TObject(I + 1));
            if (SelIdx = 0) and TProcessProfile.SameDenyRules(ACurrentRules,
                Setts.DenyRuleSets[I].Rules) and
                (Length(Setts.DenyRuleSets[I].Rules) > 0) then
                SelIdx := I + 1;
        end;
        cbTemplates.ItemIndex := SelIdx;
    finally
        cbTemplates.Items.EndUpdate;
    end;
end;

function TWindowDenyBuilderDialog.HasUnsavedChanges: Boolean;
begin
    Result := FDirty;
end;

// Кнопки переименования/удаления активны только при выборе конкретного
// шаблона: пункт 0 «Ничего не запрещено» шаблоном не является
procedure TWindowDenyBuilderDialog.UpdateTemplateButtons;
begin
    bRenameTemplate.Enabled := cbTemplates.ItemIndex > 0;
    bDeleteTemplate.Enabled := cbTemplates.ItemIndex > 0;
end;

// Индекс в TAppSettings.DenyRuleSets для выбранного пункта комбо
// (LoadTemplatesCombo хранит TObject(индекс + 1)); -1 = псевдопункт/пусто
function TWindowDenyBuilderDialog.SelectedTemplateIndex: Integer;
begin
    Result := -1;
    if cbTemplates.ItemIndex <= 0 then
        Exit;
    Result := Integer(IntPtr(cbTemplates.Items.Objects[cbTemplates.ItemIndex])) - 1;
end;

procedure TWindowDenyBuilderDialog.bRenameTemplateClick(Sender: TObject);
var
    Setts: TAppSettings;
    SetIdx, I: Integer;
    OldName, NewName: string;
begin
    Setts := AppContext.SettingsManager.Data;
    SetIdx := SelectedTemplateIndex;
    if (SetIdx < 0) or (SetIdx > High(Setts.DenyRuleSets)) then
        Exit;

    OldName := Setts.DenyRuleSets[SetIdx].Name;

    NewName := OldName;
    if not MessagesHandler.AskInput(
        TUIStateLoader.GetMessage('Settings.DenySetsRenameTitle'),
        TUIStateLoader.GetMessage('Settings.DenySetsRenamePrompt'),
        NewName) then
        Exit;

    NewName := Trim(NewName);
    if (NewName = '') or SameText(NewName, OldName) then
        Exit;

    // Уникальность имён - инвариант санитайзера настроек: конфликт отклоняем
    for I := 0 to High(Setts.DenyRuleSets) do
        if (I <> SetIdx) and SameText(Setts.DenyRuleSets[I].Name, NewName) then
        begin
            MessagesHandler.ShowError(TUIStateLoader.GetMessage(
                'Settings.DenySetsNameExistsFormat', [NewName]));
            Exit;
        end;

    Setts.DenyRuleSets[SetIdx].Name := NewName;

    // Переименование активного шаблона не должно осиротить имя: санитайзер
    // сбросил бы набор в «Ничего не запрещено» при следующем запуске
    if SameText(Setts.ActiveDenyRuleSet, OldName) then
        Setts.ActiveDenyRuleSet := NewName;

    AppContext.SettingsManager.Data := Setts;
    AppContext.SettingsManager.Save;

    if SameText(FActiveTemplateName, OldName) then
        FActiveTemplateName := NewName;

    LoadTemplatesCombo(FRules);
    UpdateTemplateButtons;
end;

procedure TWindowDenyBuilderDialog.bDeleteTemplateClick(Sender: TObject);
var
    Setts: TAppSettings;
    SetIdx: Integer;
    Name: string;
begin
    Setts := AppContext.SettingsManager.Data;
    SetIdx := SelectedTemplateIndex;
    if (SetIdx < 0) or (SetIdx > High(Setts.DenyRuleSets)) then
        Exit;

    Name := Setts.DenyRuleSets[SetIdx].Name;
    if not MessagesHandler.AskConfirmation(
        Format(TUIStateLoader.GetMessage('Settings.DenySetsDeleteConfirmFormat'), [Name]),
        TUIStateLoader.GetMessage('Settings.DenySetsDeleteTitle')) then
        Exit;

    // Шаблон - снимок: удаление не трогает ни текущий набор в редакторе,
    // ни активный GlobalTitleDenyRules; галочка в меню сместится по значению
    Delete(Setts.DenyRuleSets, SetIdx, 1);

    // Имя удалённого шаблона не должно остаться активным
    if SameText(Setts.ActiveDenyRuleSet, Name) then
        Setts.ActiveDenyRuleSet := '';

    AppContext.SettingsManager.Data := Setts;
    AppContext.SettingsManager.Save;

    if SameText(FActiveTemplateName, Name) then
        FActiveTemplateName := '';

    LoadTemplatesCombo(FRules);
    UpdateTemplateButtons;
end;

function TWindowDenyBuilderDialog.PromptSaveTemplate: Boolean;
var
    Setts: TAppSettings;
    NewName: string;
    ExistingIdx, I: Integer;
    NewSet: TDenyRuleSet;
begin
    Result := False;

    NewName := '';
    if not MessagesHandler.AskInput(
        TUIStateLoader.GetMessage('Settings.DenySetsSaveTitle'),
        TUIStateLoader.GetMessage('Settings.DenySetsSavePrompt'),
        NewName) then
        Exit;

    NewName := Trim(NewName);
    if NewName = '' then
        Exit;

    Setts := AppContext.SettingsManager.Data;

    // Повторное сохранение под существующим именем = перезапись шаблона
    ExistingIdx := -1;
    for I := 0 to High(Setts.DenyRuleSets) do
        if SameText(Setts.DenyRuleSets[I].Name, NewName) then
        begin
            ExistingIdx := I;
            Break;
        end;

    NewSet := Default(TDenyRuleSet);
    NewSet.Name := NewName;
    // Копия правил: шаблон - снимок, не ссылка на живой набор
    NewSet.Rules := Copy(FRules, 0, Length(FRules));

    if ExistingIdx >= 0 then
        Setts.DenyRuleSets[ExistingIdx] := NewSet
    else
    begin
        SetLength(Setts.DenyRuleSets, Length(Setts.DenyRuleSets) + 1);
        Setts.DenyRuleSets[High(Setts.DenyRuleSets)] := NewSet;
    end;

    Setts.ActiveDenyRuleSet := NewName;
    AppContext.SettingsManager.Data := Setts;
    AppContext.SettingsManager.Save;

    FActiveTemplateName := NewName;
    FDirty := False;
    LoadTemplatesCombo(FRules);
    UpdateTemplateButtons;
    Result := True;
end;

procedure TWindowDenyBuilderDialog.ApplyTemplate(const AName: string);
var
    Setts: TAppSettings;
    I, SetIdx: Integer;
begin
    Setts := AppContext.SettingsManager.Data;
    SetIdx := -1;
    for I := 0 to High(Setts.DenyRuleSets) do
        if SameText(Setts.DenyRuleSets[I].Name, AName) then
        begin
            SetIdx := I;
            Break;
        end;
    if SetIdx < 0 then
        Exit;

    // Копия правил шаблона в редактор; активное имя запоминаем, чтобы
    // bOK мог сохранить выбор ActiveDenyRuleSet
    FRules := Copy(Setts.DenyRuleSets[SetIdx].Rules, 0,
        Length(Setts.DenyRuleSets[SetIdx].Rules));
    FActiveTemplateName := Setts.DenyRuleSets[SetIdx].Name;
    FEditingIndex := -1;

    FUpdating := True;
    try
        RebuildRuleList;
        if Length(FRules) > 0 then
            lvRules.ItemIndex := 0;
    finally
        FUpdating := False;
    end;

    // Первый пункт выделяется при FUpdating=true без OnSelectItem: либо
    // загружаем его в редактор явно, либо сбрасываем редактор в «пусто» -
    // иначе превью строит правило из текста прошлого правила
    if Length(FRules) > 0 then
        LoadRuleToEditor(FRules[0])
    else
        ResetEditor;

    FDirty := False;
    RefreshGenerated;
    RefreshPreview;
end;

procedure TWindowDenyBuilderDialog.bSaveTemplateClick(Sender: TObject);
begin
    PromptSaveTemplate;
end;

procedure TWindowDenyBuilderDialog.SaveActiveTemplateName;
var
    Setts: TAppSettings;
begin
    Setts := AppContext.SettingsManager.Data;
    Setts.ActiveDenyRuleSet := FActiveTemplateName;
    AppContext.SettingsManager.Data := Setts;
    AppContext.SettingsManager.Save;
end;

procedure TWindowDenyBuilderDialog.cbTemplatesChange(Sender: TObject);
var
    Name: string;
    Idx: Integer;
    Confirmed: Boolean;
begin
    if FUpdating then
        Exit;
    if cbTemplates.ItemIndex < 0 then
        Exit;

    Idx := Integer(IntPtr(cbTemplates.Items.Objects[cbTemplates.ItemIndex]));

    // Пункт 0 - «Ничего не запрещено»: очистка списка правил
    if Idx = 0 then
        Name := ''
    else
        Name := cbTemplates.Items[cbTemplates.ItemIndex];

    // Переключение с несохранёнными правками требует подтверждения:
    // текущий набор не записан в шаблон и будет потерян
    if HasUnsavedChanges then
    begin
        Confirmed := MessagesHandler.AskWarning(
            TUIStateLoader.GetMessage('Settings.DenySetsSwitchConfirm'),
            TUIStateLoader.GetMessage('Common.Warning'));
        if not Confirmed then
        begin
            FUpdating := True;
            try
                LoadTemplatesCombo(FRules);
                UpdateTemplateButtons;
            finally
                FUpdating := False;
            end;
            Exit;
        end;
    end;

    UpdateTemplateButtons;

    if Name = '' then
    begin
        FRules := nil;
        FActiveTemplateName := '';
        FEditingIndex := -1;
        FUpdating := True;
        try
            RebuildRuleList;
        finally
            FUpdating := False;
        end;
        ResetEditor;
        FDirty := False;
    end
    else
        ApplyTemplate(Name);
end;

procedure TWindowDenyBuilderDialog.lvPreviewDblClick(Sender: TObject);
var
    Item: TListItem;
begin
    Item := lvPreview.Selected;
    if Item = nil then
        Exit;
    leText.Text := Item.Caption;
end;

function JoinDenyErrors(const AErrors: TArray<string>): string;
var
    ErrorText: string;
begin
    Result := '';
    for ErrorText in AErrors do
    begin
        if Result <> '' then
            Result := Result + sLineBreak;
        Result := Result + ErrorText;
    end;
end;

function PolicyFileStem(const AName: string): string;
var
    Ch: Char;
begin
    Result := '';
    for Ch in AName do
        if CharInSet(Ch, ['\', '/', ':', '*', '?', '"', '<', '>', '|']) then
            Result := Result + '_'
        else
            Result := Result + Ch;
    Result := Trim(Result);
    if Result = '' then
        Result := 'deny-set';
end;

procedure TWindowDenyBuilderDialog.bImportClick(Sender: TObject);
var
    Dialog: TOpenDialog;
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
begin
    Dialog := TOpenDialog.Create(Self);
    try
        Dialog.Title := TUIStateLoader.GetMessage('Settings.DenySetsImportTitle');
        Dialog.Filter := TUIStateLoader.GetMessage('Settings.DenySetsJsonFilter');
        Dialog.DefaultExt := 'json';
        Dialog.Options := Dialog.Options + [ofFileMustExist];
        if not Dialog.Execute then
            Exit;

        if not TDenyPolicyService.LoadFromFile(Dialog.FileName, Policy, Errors) then
        begin
            MessagesHandler.ShowError(Format(
                TUIStateLoader.GetMessage('Settings.DenySetsImportFailed'),
                [JoinDenyErrors(Errors)]));
            Exit;
        end;

        if (Length(FRules) > 0) and not MessagesHandler.AskWarning(
            TUIStateLoader.GetMessage('Settings.DenySetsImportConfirm'),
            TUIStateLoader.GetMessage('Common.Warning')) then
            Exit;

        // Импорт заменяет черновик редактора, но не настройки: применение
        // происходит по OK, как и у правил, добавленных вручную
        FRules := Copy(Policy.Rules, 0, Length(Policy.Rules));
        FActiveTemplateName := '';
        FEditingIndex := -1;

        FUpdating := True;
        try
            RebuildRuleList;
            if Length(FRules) > 0 then
                lvRules.ItemIndex := 0;
        finally
            FUpdating := False;
        end;

        if Length(FRules) > 0 then
            LoadRuleToEditor(FRules[0])
        else
            ResetEditor;

        MarkDirty;
        RefreshGenerated;
        RefreshPreview;
        MessagesHandler.ShowInfo(Format(
            TUIStateLoader.GetMessage('Settings.DenySetsImportDone'),
            [Length(FRules), Dialog.FileName]));
    finally
        Dialog.Free;
    end;
end;

procedure TWindowDenyBuilderDialog.bExportClick(Sender: TObject);
var
    Dialog: TSaveDialog;
    Policy: TDenyRuleSet;
    Errors: TArray<string>;
    PolicyName: string;
begin
    if Length(FRules) = 0 then
    begin
        MessagesHandler.ShowError(
            TUIStateLoader.GetMessage('Settings.DenySetsExportEmpty'));
        Exit;
    end;

    PolicyName := FActiveTemplateName;
    if not MessagesHandler.AskInput(
        TUIStateLoader.GetMessage('Settings.DenySetsExportNameTitle'),
        TUIStateLoader.GetMessage('Settings.DenySetsExportNamePrompt'),
        PolicyName) then
        Exit;
    PolicyName := Trim(PolicyName);
    if PolicyName = '' then
        Exit;

    Policy := Default(TDenyRuleSet);
    Policy.Name := PolicyName;
    Policy.Rules := Copy(FRules, 0, Length(FRules));
    if not TDenyPolicyService.Validate(Policy, Errors) then
    begin
        MessagesHandler.ShowError(Format(
            TUIStateLoader.GetMessage('Settings.DenySetsExportInvalid'),
            [JoinDenyErrors(Errors)]));
        Exit;
    end;

    Dialog := TSaveDialog.Create(Self);
    try
        Dialog.Title := TUIStateLoader.GetMessage('Settings.DenySetsExportTitle');
        Dialog.Filter := TUIStateLoader.GetMessage('Settings.DenySetsJsonFilter');
        Dialog.DefaultExt := 'json';
        Dialog.FileName := PolicyFileStem(PolicyName) + '.json';
        if not Dialog.Execute then
            Exit;

        if not TDenyPolicyService.SaveToFile(Dialog.FileName, Policy) then
        begin
            MessagesHandler.ShowError(Format(
                TUIStateLoader.GetMessage('Settings.DenySetsExportFailed'),
                [Dialog.FileName]));
            Exit;
        end;

        MessagesHandler.ShowInfo(Format(
            TUIStateLoader.GetMessage('Settings.DenySetsExportDone'),
            [Length(Policy.Rules), Dialog.FileName]));
    finally
        Dialog.Free;
    end;
end;

procedure TWindowDenyBuilderDialog.bOKClick(Sender: TObject);
var
    I: Integer;
begin
    if FSingleMode then
    begin
        if Trim(leText.Text) = '' then
        begin
            MessagesHandler.ShowError(TUIStateLoader.GetMessage('Settings.DenyRulesEmptyText'));
            leText.SetFocus;
            Exit;
        end;

        if not IsValidRegex(CurrentPattern) then
        begin
            MessagesHandler.ShowError(TUIStateLoader.GetMessage('Settings.ApplicationsProfileInvalidRegex', [CurrentPattern]));
            leText.SetFocus;
            Exit;
        end;

        ModalResult := mrOk;
        Exit;
    end;

    // Правило, которое не может сработать, не имеет права выглядеть
    // активным: на OK проверяется весь набор
    for I := 0 to High(FRules) do
        if (Trim(FRules[I].Pattern) = '') or (not IsValidRegex(FRules[I].Pattern)) then
        begin
            MessagesHandler.ShowError(TUIStateLoader.GetMessage('Settings.DenyRulesBadPattern',
                [RuleDisplayName(FRules[I]), FRules[I].Pattern]));
            if I < lvRules.Items.Count then
                lvRules.ItemIndex := I;
            Exit;
        end;

    ModalResult := mrOk;
end;

end.
