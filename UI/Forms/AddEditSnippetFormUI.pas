unit AddEditSnippetFormUI;

interface

uses
{$IFNDEF SSK_NO_AI}
    UI.Services.AIService,
{$ENDIF}
    BaseFormUI,
    Common.DraftStore,
    Core.CompletionEngine,
    Core.Entities.Snippet,
    Core.Interfaces.App,
    Core.Interfaces.Services,
    Core.Interfaces.Settings,
    Core.Interfaces.UI,
    Core.TextDiff,
    CustomBashSyn,
    MacroCardController,
    MacroCardPlugin,
    MacroSyn,
    SecurityMarkerPlugin,
    SynCompletionProposal,
    SynEdit,
    SynEditHighlighter,
    SynEditMiscClasses,
    SynEditRegexSearch,
    SynEditTypes,
    SynHighlighterMarkdown,
    SynHighlighterMulti,
    SynHighlighterUNIXShellScript,
    System.Classes,
    System.SysUtils,
    System.Types,
    Vcl.ComCtrls,
    Vcl.Controls,
    Vcl.ExtCtrls,
    Vcl.Forms,
    Vcl.Menus,
    Vcl.StdCtrls,
    // Подцепляем последним:
    HintTextEdit,
    System.Actions,
    Vcl.ActnList
    ;

type
    TOriginalSnippet = record
        Title: string;
        Content: string;
        Comment: string;
        Tags: string;
        Language: string;
        LanguageLocked: Boolean;
        SecurityIgnore: Boolean;
    end;

    TAddEditSnippetForm = class(TBaseForm)
        pLeft: TPanel;
        lbCaption: TLabel;
        ebTitle: TEdit;
        lbAllTags: TLabel;
        lbSelectedTags: TLabel;
        lvSelectedTags: TListView;
        pBottom: TPanel;
        bOK: TButton;
        bCancel: TButton;
        bHistory: TButton;
        bDiff: TButton;
        bTargets: TButton;
        lvAllTags: TListView;
        SynUNIXShellScriptSyn: TSynUNIXShellScriptSyn;
        SynEditRegexSearch: TSynEditRegexSearch;
        SynCompletionProposal: TSynCompletionProposal;
        tmrReloadCommands: TTimer;
        SynMarkdownSyn: TSynMarkdownSyn;
        MainMenu: TMainMenu;
        nAI: TMenuItem;
        nShowAIPrompt: TMenuItem;
        nAISettings: TMenuItem;
        cbIgnoreSecurityChecks: TCheckBox;
        chkAutoLanguage: TCheckBox;
        bForceDetect: TButton;
        tmrSecurityScan: TTimer;
        sbBottom: TStatusBar;
        pClient: TPanel;
        pnlTop: TPanel;
        bAISettings: TButton;
        cbAIModel: TComboBox;
        cbAIHub: TComboBox;
        cbLanguage: TComboBox;
        pcSnippet: TPageControl;
        tsSnippet: TTabSheet;
        sMiddle: TSplitter;
        pAIOverlay: TPanel;
        pAIQuick: TPanel;
        bAITitle: TButton;
        bAITags: TButton;
        bAIExplain: TButton;
        bAICancel: TButton;
        pAIStatus: TLabel;
        pbLoading: TProgressBar;
        mAIPrompt: TSynEdit;
        mComment: TSynEdit;
        tsMacros: TTabSheet;
        mInfo: TMemo;
        bMacroInsert: TButton;
        pmMacroCard: TPopupMenu;
        pmMacroInsert: TPopupMenu;
        spTopLeft: TSplitter;
        mContent: TSynEdit;
        ActionList: TActionList;
        actShowAIForm: TAction;
        actConfigureAI: TAction;
        procedure actConfigureAIExecute(Sender: TObject);
        procedure actShowAIFormExecute(Sender: TObject);
        procedure bAISettingsClick(Sender: TObject);
        procedure bHistoryClick(Sender: TObject);
        procedure bDiffClick(Sender: TObject);
        procedure bTargetsClick(Sender: TObject);
        procedure FormDestroy(Sender: TObject);
        procedure FormCreate(Sender: TObject);
        procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
        function GetSnippet: TSnippetDTO;
        procedure FormShow(Sender: TObject);
        procedure ebCategorySearchChange(Sender: TObject);
        procedure bOKClick(Sender: TObject);
        procedure bCancelClick(Sender: TObject);
        procedure cbAIHubChange(Sender: TObject);
        procedure cbAIModelChange(Sender: TObject);
        procedure cbLanguageChange(Sender: TObject);
        procedure bForceDetectClick(Sender: TObject);
        procedure chkAutoLanguageClick(Sender: TObject);
        procedure cbIgnoreSecurityChecksClick(Sender: TObject);
        procedure FormClose(Sender: TObject; var Action: TCloseAction);
{$IFNDEF SSK_NO_AI}
        procedure FormCloseQueryAI(Sender: TObject; var CanClose: Boolean);
{$ENDIF}
        procedure lvAllTagsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
        procedure lvAllTagsDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean);
        procedure lvAllTagsDragDrop(Sender, Source: TObject; X, Y: Integer);
        procedure lvAllTagsDblClick(Sender: TObject);
        procedure mAIPromptKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
{$IFNDEF SSK_NO_AI}
        procedure bAITitleClick(Sender: TObject);
        procedure bAITagsClick(Sender: TObject);
        procedure bAIExplainClick(Sender: TObject);
        procedure bAICancelClick(Sender: TObject);
{$ENDIF}
        procedure mContentChange(Sender: TObject);
        procedure mContentKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
        procedure mContentProcessCommand(Sender: TObject; var Command: TSynEditorCommand; var Char: WideChar; Data: Pointer);
        procedure mContentProcessUserCommand(Sender: TObject; var Command: TSynEditorCommand; var Char: WideChar; Data: Pointer);
        procedure mContentStatusChange(Sender: TObject; Changes: TSynStatusChanges);
        procedure mContentMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
        procedure mContentMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
        procedure mContentMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
        procedure mContentMouseCursor(Sender: TObject; const aLineCharPos: TBufferCoord; var aCursor: TCursor);
        procedure mContentDblClick(Sender: TObject);
        procedure bMacroInsertClick(Sender: TObject);
        procedure bMacroHelpClick(Sender: TObject);
        procedure miCardEditClick(Sender: TObject);
        procedure miCardDuplicateClick(Sender: TObject);
        procedure miCardDeleteClick(Sender: TObject);
        procedure miCardCopyClick(Sender: TObject);
        procedure miEditCopyClick(Sender: TObject);
        procedure miEditCutClick(Sender: TObject);
        procedure miEditPasteClick(Sender: TObject);
        procedure miInsTemplateClick(Sender: TObject);
        procedure SynCompletionProposalExecute(Kind: SynCompletionType; Sender: TObject; var CurrentInput: string; var x, y: Integer; var CanExecute: Boolean);
        procedure tmrReloadCommandsTimer(Sender: TObject);
        procedure tmrLangDetectTimer(Sender: TObject);
        procedure tmrSecurityScanTimer(Sender: TObject);
    protected
        procedure Loaded; override;
        procedure DoShownOnScreen; override;
    private
{$IFNDEF SSK_NO_AI}
        FIsAICanceled: Boolean;
{$ENDIF}
        FFirstShow: Boolean;

        FSnippet: TSnippetDTO;
        FOriginalSnippet: TOriginalSnippet;
        FCategoryID: Integer;
        FUserID: Integer;
        FIsEditMode: Boolean;
        FBlockEnter: Boolean;
        FCurrentHighlighter: TSynCustomHighlighter;
        FCurrentMulti: TSynMultiSyn;
        FMacroBodySyn: TMacroBodySyn;
        FCurrentLanguage: string;
        FLangTimer: TTimer;
        FLangLocked: Boolean;
        FLangSyncing: Boolean;
        FSuppressDetect: Boolean;
        FSuppressSecurityConfirm: Boolean;
        FDetectBaselineText: string;
        FCompletionEngine: TCompletionEngine;
{$IFNDEF SSK_NO_AI}
        FAIService: IAIService;
        FAIThread: TThread;
        FAIInProgress: Boolean;
{$ENDIF}
        FWasSecuritySafe: Boolean;
        FRestoredInDB: Boolean;
        FMacroCards: TMacroCardController;
        FCardPlugin: TMacroCardPlugin;
        FSecurityPlugin: TSecurityMarkerPlugin;
        FInsertTemplates: TStringList;
        FSecurityStatusText: string;
        FDragCard: Integer;
        FDragActive: Boolean;
        FDragDropOffset: Integer;
        FSaveDragCursor: TCursor;

        FDraftStore: TDraftStore;
        FDraftTimer: TTimer;
        FDraftSuspend: Boolean;
        FDraftRestoreDone: Boolean;

{$IFNDEF SSK_NO_AI}
        procedure ShowAIOverlay;
        procedure ExecuteAICommand;
        function BuildAIService: IAIService;
        function ConfirmAIContext(const AContext: string): Boolean;
        procedure RunAITask(const AInstruction, AContext: string;
            const AOnResult: TProc<string>);
        procedure SetAIBusyState(const ABusy: Boolean);
        procedure UpdateAIContextStatus;
        function IsAIConfigured: Boolean;
        procedure ApplySuggestedTags(const Suggestions: TArray<string>);
{$ENDIF}
        function IsAutocompleteVisible: Boolean;
        procedure SetSyntax;
        procedure ApplySnippetLanguage(const ALanguage: string);
        function DetectSnippetLanguageSmart(const AContent: string): string;
        // Принудительный пересчёт языка: в обход дебаунса, порогов существенности
        // и замка автоопределения (кнопка в панели инструментов редактора)
        procedure ForceDetectLanguage;
        procedure SyncLanguageCombo;
        procedure UpdateAutoLanguageCheck;
{$IFNDEF SSK_NO_AI}
        procedure PopulateHubs;
        procedure PopulateModels(HubIndex: Integer);
{$ENDIF}
        procedure UpdateSecurityStatusUI(IsSafe: Boolean; const Reason: string);
{$IFNDEF SSK_NO_AI}
        procedure AIThreadTerminated(Sender: TObject);
{$ENDIF}
        procedure SetupMacroCards;
        procedure UpdateMacroCardMenuVisibility(AOnCard: Boolean);
        procedure UpdateSelectedCard;
        procedure UpdateStatusBar;
        procedure GotoMacroCard(CardPos: Integer);
        function CardPosAtCaret: Integer;
        function CardInsideAtCaret: Integer;
        procedure EditMacroCard(CardPos: Integer);
        procedure FinishCardDrag;
        procedure InsertMacroTemplate(const Template: string);
        // Сборка unified-диффа сохраняемых текстов (контент + комментарий);
        // пустой массив = текстовых правок нет. AOtherChanges - сводка
        // изменённых нетекстовых полей для шапки окна просмотра
        function BuildSaveDiff(const ANewContent, ANewComment: string;
            out AOtherChanges: string): TArray<TDiffLine>;

        procedure DraftTouch(Sender: TObject);
        procedure tmrDraftSaveTick(Sender: TObject);
        function DraftKey: string;
        function BuildDraftPayload: TDraftPayload;
        function JoinDraftTags(const P: TDraftPayload): string;
        function DraftDiffers(const P: TDraftPayload): Boolean;
        procedure ApplyDraft(const P: TDraftPayload);
        procedure TryRestoreDraft;
        procedure DeleteCurrentDraft;
    public
        // Проверка "есть ли реальные правки" для FormCloseQueryAI; публичная,
        // чтобы регрессия Tests.DirtyDetection вызывала её напрямую
        function IsSnippetChanged: Boolean;

        procedure Prepare(IsEditMode: Boolean; const Snippet: TSnippetDTO; CatID, UserID: Integer);

        property Snippet: TSnippetDTO read FSnippet write FSnippet;
        property CategoryID: Integer read FCategoryID write FCategoryID;
        property UserID: Integer read FUserID write FUserID;
        property Restored: Boolean read FRestoredInDB;

        constructor Create(Owner: TComponent); override;
        procedure DoInitialize; override;

        class function ExecuteAdd(Owner: TComponent; AppContext: IAppContext; CategoryID, UserID: Integer): Boolean;
        class function ExecuteEdit(Owner: TComponent; AppContext: IAppContext; var SnippetToEdit: TSnippetDTO): Boolean;
    end;

implementation

uses
{$IFNDEF SSK_NO_AI}
    UI.Services.AITextCleaner,
    AISettingsFormUI,
{$ENDIF}
    Common.Consts,
    Common.SnippetLanguageDetect,
    Common.SnippetLanguageNB,
    Common.SnippetLanguages,
    Common.Localization,
    Common.Settings,
    Common.Helpers,
    Core.Entities.Tag,
    HistoryFormUI,
    MainFormUI,
    MacroCardEditorFormUI,
    MacroEngine,
    MacroInputTypes,
    SecurityScanner,
    SnippetDiffFormUI,
    SnippetTargetsUI,
    SynEditKeyCmds,
    SynHighlighterFactory,
    SynThemeAdapter,
    System.DateUtils,
    System.Generics.Collections,
    UI.BusyIndicator,
    UI.Helpers,
    UI.HoverHelpManager,
    Vcl.Graphics,
    Winapi.ActiveX,
    Winapi.Windows
    ;

{$R *.dfm}

const
    ecCardNext = ecUserFirst;
    ecCardPrev = ecUserFirst + 1;
    ecCardNextLine = ecUserFirst + 2;
    ecCardPrevLine = ecUserFirst + 3;

constructor TAddEditSnippetForm.Create(Owner: TComponent);
begin
    inherited Create(Owner);
end;

procedure TAddEditSnippetForm.actConfigureAIExecute(Sender: TObject);
begin
{$IFDEF SSK_NO_AI}
    MessagesHandler.ShowInfo(
        TUIStateLoader.GetMessage('Security.SecurityDisabledNotice'));
{$ELSE}
    bAISettingsClick(bAISettings);
{$ENDIF}
end;

procedure TAddEditSnippetForm.actShowAIFormExecute(Sender: TObject);
begin
{$IFDEF SSK_NO_AI}
    MessagesHandler.ShowInfo(
        TUIStateLoader.GetMessage('Security.SecurityDisabledNotice'));
{$ELSE}
    if not IsAIConfigured then
    begin
        MessagesHandler.ShowWarning(
            TUIStateLoader.GetMessage('AddEditSnippet.AIChooseModelError'));
        TAISettingsForm.ExecuteGlobal(Application, AppContext);
        PopulateHubs;
        if not IsAIConfigured then
            Exit;
    end;
    ShowAIOverlay;
{$ENDIF}
end;

{$IFNDEF SSK_NO_AI}
procedure TAddEditSnippetForm.AIThreadTerminated(Sender: TObject);
begin
    // Этот код выполняется в главном потоке, когда фоновый поток завершился сам
    if Sender = FAIThread then
        FreeAndNil(FAIThread);
end;
{$ENDIF}

procedure TAddEditSnippetForm.bAISettingsClick(Sender: TObject);
begin
{$IFDEF SSK_NO_AI}
    MessagesHandler.ShowInfo(
        TUIStateLoader.GetMessage('Security.SecurityDisabledNotice'));
{$ELSE}
    TAISettingsForm.ExecuteGlobal(Application, AppContext);
    PopulateHubs;
{$ENDIF}
end;

procedure TAddEditSnippetForm.bTargetsClick(Sender: TObject);
begin
    if FSnippet.ID > 0 then
        TSnippetTargetsDialog.Execute(Self, AppContext, FSnippet.UserID, FSnippet.ID)
    else
        MessagesHandler.ShowInfo(TUIStateLoader.GetMessage('Terminal.TargetSaveSnippetFirst'));
end;

procedure TAddEditSnippetForm.bHistoryClick(Sender: TObject);
var
    Ver: TSnippetVersionDTO;
begin
    if FSnippet.ID <= 0 then
        Exit;

    Ver := Default(TSnippetVersionDTO);
    if THistoryForm.Execute(Self, AppContext, FSnippet.ID, Ver) then
    begin
        ebTitle.Text := Ver.Title;
        mContent.Text := Ver.Content;
        mComment.Text := Ver.Comment;

        FOriginalSnippet.Title := Ver.Title;
        FOriginalSnippet.Content := Ver.Content;
        FOriginalSnippet.Comment := Ver.Comment;
        FRestoredInDB := True;
    end;
end;

procedure TAddEditSnippetForm.FormDestroy(Sender: TObject);
begin
    // Исправление утечки TSynDropTarget:
    // Принудительно отключаем OLE Drag&Drop до того, как уничтожатся Handle окон.
    if mContent.HandleAllocated then RevokeDragDrop(mContent.Handle);
    if mComment.HandleAllocated then RevokeDragDrop(mComment.Handle);
    if mAIPrompt.HandleAllocated then RevokeDragDrop(mAIPrompt.Handle);

    FreeAndNil(FCardPlugin);
    FreeAndNil(FSecurityPlugin);
    FreeAndNil(FMacroCards);
    FreeAndNil(FInsertTemplates);
    FreeAndNil(FDraftStore);

    FreeAndNil(FCurrentMulti);
    FreeAndNil(FCurrentHighlighter);
    FreeAndNil(FMacroBodySyn);

    if Assigned(FCompletionEngine) then
        FCompletionEngine.Free;

{$IFNDEF SSK_NO_AI}
    FIsAICanceled := True; // Сигнал потоку остановиться

    if Assigned(FAIThread) then
    begin
        // Отвязываем событие, чтобы оно не "выстрелило" после ручного удаления потока
        FAIThread.OnTerminate := nil;

        // Очищаем очередь UI-задач (Queue) этого потока,
        // чтобы они не попытались обратиться к уничтоженным контролам.
        TThread.RemoveQueuedEvents(FAIThread);

        // Дожидаемся корректного завершения и освобождаем память
        FAIThread.WaitFor;
        FreeAndNil(FAIThread);
    end;
{$ENDIF}
end;

procedure TAddEditSnippetForm.DoInitialize;
begin
    // Создаем движок автокомплита: единый файл с секциями по языкам
    FCompletionEngine := TCompletionEngine.Create;
    FCompletionEngine.LoadFromJsonFile(ResolvePath('autocomplete.json'));

    // Схема подсветки макросов: одна на все языки
    FMacroBodySyn := TMacroBodySyn.Create(nil);

    // Автодетект языка запускается только после существенных правок текста:
    // ручной выбор фиксируется флагом LanguageLocked и переживает переоткрытие
    FLangLocked := False;
    FSuppressDetect := False;
    FLangSyncing := False;
    FDetectBaselineText := '';
    FLangTimer := TTimer.Create(Self);
    FLangTimer.Interval := 1000;
    FLangTimer.Enabled := False;
    FLangTimer.OnTimer := tmrLangDetectTimer;

    FDraftStore := TDraftStore.Create(ResolvePath('Drafts', True),
        TDraftStore.DbScopeFor(AppContext.DatabaseManager.DatabaseFile));
    FDraftTimer := TTimer.Create(Self);
    FDraftTimer.Interval := 4000;
    FDraftTimer.Enabled := False;
    FDraftTimer.OnTimer := tmrDraftSaveTick;

    // Сразу применяем подсветку синтаксиса до показа формы (не ждем таймер)
    FCurrentLanguage := SNIPPET_LANG_BASH;
    SyncLanguageCombo;
    UpdateAutoLanguageCheck;
    SetSyntax;

    // Карточки макросов в mContent
    SetupMacroCards;

    // Регистрация подсказок
    RegisterHelp(mContent, hipTopRight, 'Help.AddEditSnippet.mContent', hkCustomForm);
    RegisterHelp(mComment, hipTopRight, 'Help.AddEditSnippet.mComment', hkCustomForm);
    RegisterHelp(lvAllTags, hipTopRight, 'Help.AddEditSnippet.lvAllTags', hkCustomForm);
    RegisterHelp(lvSelectedTags, hipTopRight, 'Help.AddEditSnippet.lvAllTags', hkCustomForm);
end;

function TAddEditSnippetForm.IsAutocompleteVisible: Boolean;
begin
    Result := Assigned(SynCompletionProposal.Form) and SynCompletionProposal.Form.Visible;
end;

function TAddEditSnippetForm.IsSnippetChanged: Boolean;
var
    TagsStr: string;
    UIContent, DBContent: string;
    UIComment, DBComment: string;
    I: Integer;
begin
    TagsStr := '';
    for I := 0 to lvSelectedTags.Items.Count - 1 do
        TagsStr := TagsStr + ';' + lvSelectedTags.Items[I].Caption;

    UIContent := StringReplace(mContent.Text, #13#10, #10, [rfReplaceAll]);
    DBContent := StringReplace(FOriginalSnippet.Content, #13#10, #10, [rfReplaceAll]);
    UIComment := StringReplace(mComment.Text, #13#10, #10, [rfReplaceAll]);
    DBComment := StringReplace(FOriginalSnippet.Comment, #13#10, #10, [rfReplaceAll]);

    Result :=
        (ebTitle.Text <> FOriginalSnippet.Title) or
        (UIContent <> DBContent) or
        (UIComment <> DBComment) or
        (TagsStr <> FOriginalSnippet.Tags) or
        (FCurrentLanguage <> NormalizeSnippetLanguage(FOriginalSnippet.Language)) or
        (FLangLocked <> FOriginalSnippet.LanguageLocked) or
        (cbIgnoreSecurityChecks.Checked <> FOriginalSnippet.SecurityIgnore);
end;

function TAddEditSnippetForm.DraftKey: string;
begin
    if FIsEditMode then
        Result := IntToStr(FSnippet.ID)
    else
        Result := DRAFT_NEW_KEY;
end;

procedure TAddEditSnippetForm.DraftTouch(Sender: TObject);
begin
    if FDraftSuspend or (FDraftStore = nil) then
        Exit;
    FDraftTimer.Enabled := False;
    FDraftTimer.Enabled := True;
end;

procedure TAddEditSnippetForm.tmrDraftSaveTick(Sender: TObject);
var
    P: TDraftPayload;
begin
    FDraftTimer.Enabled := False;
    if FDraftSuspend or (FDraftStore = nil) then
        Exit;
    if IsSnippetChanged then
    begin
        P := BuildDraftPayload;
        FDraftStore.SaveDraft(P);
    end
    else
        FDraftStore.DeleteDraft(DraftKey);
end;

function TAddEditSnippetForm.BuildDraftPayload: TDraftPayload;
var
    I: Integer;
begin
    Result := Default(TDraftPayload);
    Result.Key := DraftKey;
    Result.Title := ebTitle.Text;
    Result.Content := StringReplace(mContent.Text, #13#10, #10, [rfReplaceAll]);
    Result.Comment := StringReplace(mComment.Text, #13#10, #10, [rfReplaceAll]);
    Result.Language := NormalizeSnippetLanguage(FCurrentLanguage);
    Result.LanguageLocked := FLangLocked;
    Result.SecurityIgnore := cbIgnoreSecurityChecks.Checked;
    SetLength(Result.Tags, lvSelectedTags.Items.Count);
    for I := 0 to lvSelectedTags.Items.Count - 1 do
        Result.Tags[I] := lvSelectedTags.Items[I].Caption;
end;

function TAddEditSnippetForm.JoinDraftTags(const P: TDraftPayload): string;
var
    Tag: string;
begin
    Result := '';
    for Tag in P.Tags do
        Result := Result + ';' + Tag;
end;

function TAddEditSnippetForm.DraftDiffers(const P: TDraftPayload): Boolean;
var
    TagsStr, UIContent, DraftContent, UIComment, DraftComment: string;
    I: Integer;
begin
    TagsStr := '';
    for I := 0 to lvSelectedTags.Items.Count - 1 do
        TagsStr := TagsStr + ';' + lvSelectedTags.Items[I].Caption;
    UIContent := StringReplace(mContent.Text, #13#10, #10, [rfReplaceAll]);
    DraftContent := StringReplace(P.Content, #13#10, #10, [rfReplaceAll]);
    UIComment := StringReplace(mComment.Text, #13#10, #10, [rfReplaceAll]);
    DraftComment := StringReplace(P.Comment, #13#10, #10, [rfReplaceAll]);

    Result :=
        (ebTitle.Text <> P.Title) or
        (UIContent <> DraftContent) or
        (UIComment <> DraftComment) or
        (TagsStr <> JoinDraftTags(P)) or
        (FCurrentLanguage <> NormalizeSnippetLanguage(P.Language)) or
        (FLangLocked <> P.LanguageLocked) or
        (cbIgnoreSecurityChecks.Checked <> P.SecurityIgnore);
end;

procedure TAddEditSnippetForm.ApplyDraft(const P: TDraftPayload);
var
    I: Integer;
    Item: TListItem;
    DraftTag: string;
begin
    FDraftSuspend := True;
    try
        ebTitle.Text := P.Title;
        mComment.Text := P.Comment;

        FSuppressDetect := True;
        try
            mContent.Text := P.Content;
        finally
            FSuppressDetect := False;
        end;
        FDetectBaselineText := mContent.Text;

        FLangLocked := P.LanguageLocked;
        FCurrentLanguage := NormalizeSnippetLanguage(P.Language);
        SyncLanguageCombo;
        UpdateAutoLanguageCheck;
        SetSyntax;

        FSuppressSecurityConfirm := True;
        try
            cbIgnoreSecurityChecks.Checked := P.SecurityIgnore;
        finally
            FSuppressSecurityConfirm := False;
        end;

        lvAllTags.Items.BeginUpdate;
        lvSelectedTags.Items.BeginUpdate;
        try
            for DraftTag in P.Tags do
                for I := lvAllTags.Items.Count - 1 downto 0 do
                    if SameText(lvAllTags.Items[I].Caption, DraftTag) then
                    begin
                        Item := lvSelectedTags.Items.Add;
                        Item.Caption := lvAllTags.Items[I].Caption;
                        Item.Data := lvAllTags.Items[I].Data;
                        Item.StateIndex := 1;
                        lvAllTags.Items.Delete(I);
                        Break;
                    end;
        finally
            lvAllTags.Items.EndUpdate;
            lvSelectedTags.Items.EndUpdate;
        end;
    finally
        FDraftSuspend := False;
    end;
end;

procedure TAddEditSnippetForm.TryRestoreDraft;
var
    P: TDraftPayload;
    Baseline: Int64;
begin
    if FDraftRestoreDone or (FDraftStore = nil) then
        Exit;
    FDraftRestoreDone := True;

    if not FDraftStore.LoadDraft(DraftKey, P) then
        Exit;

    if FIsEditMode then
    begin
        if FSnippet.UpdatedAt > 0 then
            Baseline := FSnippet.UpdatedAt
        else
            Baseline := FSnippet.CreatedAt;
        if P.SavedAt <= Baseline then
        begin
            FDraftStore.DeleteDraft(DraftKey);
            Exit;
        end;
    end;

    if not DraftDiffers(P) then
    begin
        FDraftStore.DeleteDraft(DraftKey);
        Exit;
    end;

    if Application.MessageBox(
        PChar(Format(TUIStateLoader.GetMessage('Draft.RestorePrompt'),
            [DateTimeToStr(UnixToDateTime(P.SavedAt, False))])),
        PChar(TUIStateLoader.GetMessage('Draft.RestoreTitle')),
        MB_YESNO or MB_ICONQUESTION) = IDYES then
        ApplyDraft(P)
    else
        FDraftStore.DeleteDraft(DraftKey);
end;

procedure TAddEditSnippetForm.DeleteCurrentDraft;
begin
    if FDraftStore = nil then
        Exit;
    FDraftTimer.Enabled := False;
    FDraftStore.DeleteDraft(DraftKey);
end;

procedure TAddEditSnippetForm.bCancelClick(Sender: TObject);
begin
    ModalResult := mrCancel;
end;

function TAddEditSnippetForm.BuildSaveDiff(const ANewContent,
    ANewComment: string; out AOtherChanges: string): TArray<TDiffLine>;
var
    DBContent, DBComment: string;
    TagsStr: string;
    Changed: TArray<string>;
    I: Integer;

    procedure AddChanged(const AKey: string);
    begin
        SetLength(Changed, Length(Changed) + 1);
        Changed[High(Changed)] := TUIStateLoader.GetMessage(AKey);
    end;

begin
    // Тексты сравниваются в той же нормализации, что и в IsSnippetChanged
    DBContent := StringReplace(FOriginalSnippet.Content, #13#10, #10, [rfReplaceAll]);
    DBComment := StringReplace(FOriginalSnippet.Comment, #13#10, #10, [rfReplaceAll]);

    // AppendSection пропускает неизменённые тексты, поэтому пустой результат
    // означает, что правок текста нет и окно просмотра можно не показывать
    Result := [];
    Result := TTextDiff.AppendSection(Result,
        TUIStateLoader.GetMessage('Snippet.DiffSectionContent'), DBContent, ANewContent);
    Result := TTextDiff.AppendSection(Result,
        TUIStateLoader.GetMessage('Snippet.DiffSectionComment'), DBComment, ANewComment);

    // Нетекстовые поля перечисляем в шапке, чтобы сохраняемое было видно целиком
    if ebTitle.Text <> FOriginalSnippet.Title then
        AddChanged('Snippet.DiffTitle');

    TagsStr := '';
    for I := 0 to lvSelectedTags.Items.Count - 1 do
        TagsStr := TagsStr + ';' + lvSelectedTags.Items[I].Caption;
    if TagsStr <> FOriginalSnippet.Tags then
        AddChanged('Snippet.DiffTags');

    if FCurrentLanguage <> NormalizeSnippetLanguage(FOriginalSnippet.Language) then
        AddChanged('Snippet.DiffLanguage');
    if FLangLocked <> FOriginalSnippet.LanguageLocked then
        AddChanged('Snippet.DiffLocked');
    if cbIgnoreSecurityChecks.Checked <> FOriginalSnippet.SecurityIgnore then
        AddChanged('Snippet.DiffSecurity');

    AOtherChanges := '';
    if Length(Changed) > 0 then
        AOtherChanges := TUIStateLoader.GetMessage('Snippet.DiffOther', [string.Join(', ', Changed)]);
end;

procedure TAddEditSnippetForm.bDiffClick(Sender: TObject);
var
    Diff: TArray<TDiffLine>;
    Other: string;
begin
    // Просмотр правок по требованию (кнопка видна только в режиме правки);
    // сравнение с тем же снимком, на котором основан IsSnippetChanged
    Diff := BuildSaveDiff(
        StringReplace(mContent.Text, #13#10, #10, [rfReplaceAll]),
        StringReplace(mComment.Text, #13#10, #10, [rfReplaceAll]),
        Other);

    if Length(Diff) = 0 then
    begin
        ShowSimpleToast(TUIStateLoader.GetMessage('Snippet.DiffNoTextChanges'));
        Exit;
    end;

    TSnippetDiffForm.Execute(Self, AppContext, Diff, Other);
end;

procedure TAddEditSnippetForm.bOKClick(Sender: TObject);
var
    Snippet: TSnippetDTO;
    TagIDs: TList<Integer>;
    I: Integer;
    TagArr: TArray<Integer>;
    UnixText, UnixComment: string;
begin
    if Trim(ebTitle.Text) = '' then
    begin
        MessagesHandler.ShowInfo(TUIStateLoader.GetMessage('Snippet.TitleEmptyError'));
        ModalResult := mrNone;
        Exit;
    end;

    TagIDs := TList<Integer>.Create;
    try
        for i := 0 to lvSelectedTags.Items.Count - 1 do
        begin
            var TagID := Integer(lvSelectedTags.Items[i].Data);
            if TagID > 0 then
                TagIDs.Add(TagID);
        end;
        TagArr := TagIDs.ToArray;
    finally
        TagIDs.Free;
    end;

    // Контент и комментарий в БД хранятся с LF-окончаниями: SynEdit отдаёт
    // текст с теми разделителями, что определил при загрузке буфера, поэтому
    // без нормализации комментарий попадал в БД в CRLF (регрессия проверяется
    // в Tests.DirtyDetection на импортёрском CRLF-комментарии)
    UnixText := StringReplace(mContent.Text, #13#10, #10, [rfReplaceAll]);
    UnixComment := StringReplace(mComment.Text, #13#10, #10, [rfReplaceAll]);

    Snippet := Default(TSnippetDTO);
    Snippet.UserID := FUserID;
    Snippet.CategoryID := FCategoryID;
    Snippet.Title := ebTitle.Text;
    Snippet.Content := UnixText;
    Snippet.Comment := UnixComment;
    Snippet.Language := NormalizeSnippetLanguage(FCurrentLanguage);
    Snippet.LanguageLocked := FLangLocked;
    Snippet.IsSecurityCheckIgnored := cbIgnoreSecurityChecks.Checked;

    try
        if FIsEditMode then
        begin
            Snippet.ID := FSnippet.ID;
            Snippet.CreatedAt := FSnippet.CreatedAt;
            Snippet.UpdatedAt := DateTimeToUnix(Now);

            // Передаем TagArr вместо пустых скобок []
            AppContext.SnippetService.UpdateSnippet(Snippet, TagArr);
            ModalResult := mrOk;
        end
        else
        begin
            Snippet.CreatedAt := DateTimeToUnix(Now);
            Snippet.UpdatedAt := 0;

            // Передаем TagArr вместо пустых скобок []
            AppContext.SnippetService.CreateSnippet(Snippet, TagArr);
            ModalResult := mrOk;
        end;
    except
        on E: Exception do
        begin
            MessagesHandler.ShowError(TUIStateLoader.GetMessage('Snippet.SaveError', [E.Message]));
            ModalResult := mrNone;
        end;
    end;

    if ModalResult = mrOk then
        DeleteCurrentDraft;
end;

procedure TAddEditSnippetForm.cbAIHubChange(Sender: TObject);
begin
{$IFNDEF SSK_NO_AI}
    if cbAIHub.ItemIndex < 0 then
        Exit;

    // Получаем индекс хаба, который мы сохранили, и обновляем второй список
    PopulateModels(Integer(IntPtr(cbAIHub.Items.Objects[cbAIHub.ItemIndex])));
{$ENDIF}
end;

procedure TAddEditSnippetForm.cbAIModelChange(Sender: TObject);
begin
    // Выбор модели не требует UI-обновления; в корпоративном билде
    // AI-комбо скрыты и обработчик недостижим
end;

procedure TAddEditSnippetForm.cbLanguageChange(Sender: TObject);
var
    Langs: TArray<string>;
begin
    // Программная синхронизация комбобокса (загрузка, автодетект) не является
    // ручным выбором и не должна включать замок
    if FLangSyncing or FSuppressDetect then
        Exit;
    if cbLanguage.ItemIndex < 0 then
        Exit;

    // Ручной выбор фиксируется в БД (LanguageLocked) и переживает переоткрытие
    FLangLocked := True;
    UpdateAutoLanguageCheck;

    Langs := TSynHighlighterFactory.SupportedLanguages;
    FCurrentLanguage := NormalizeSnippetLanguage(Langs[cbLanguage.ItemIndex]);
    FDetectBaselineText := mContent.Text;
    SetSyntax;
    DraftTouch(Sender);
end;

procedure TAddEditSnippetForm.ApplySnippetLanguage(const ALanguage: string);
begin
    FCurrentLanguage := NormalizeSnippetLanguage(ALanguage);
    SyncLanguageCombo;
    FDetectBaselineText := mContent.Text;
    SetSyntax;
end;

procedure TAddEditSnippetForm.ForceDetectLanguage;
var
    Detected: string;
begin
    // Принудительный прогон: в обход дебаунса таймера и порога существенности
    // правок. Замок автоопределения не трогаем - кнопка выполняет ровно один
    // пересчёт, а фиксирует язык ручной выбор в комбобоксе.
    FLangTimer.Enabled := False;

    // На пустом редакторе детект дал бы bash просто как значение по умолчанию:
    // это выглядит как сломанная кнопка, поэтому объясняем причину отдельно
    if Trim(mContent.Text) = '' then
    begin
        ShowSimpleToast(TUIStateLoader.GetMessage('AddEditSnippet.DetectNoContent'));
        Exit;
    end;

    Detected := DetectSnippetLanguageSmart(mContent.Text);
    FDetectBaselineText := mContent.Text;

    if (Detected <> '') and (Detected <> FCurrentLanguage) then
        ApplySnippetLanguage(Detected);
end;

procedure TAddEditSnippetForm.bForceDetectClick(Sender: TObject);
begin
    ForceDetectLanguage;
    if mContent.CanFocus then
        mContent.SetFocus;
    DraftTouch(Sender);
end;

function TAddEditSnippetForm.DetectSnippetLanguageSmart(const AContent: string): string;
var
    NB: string;
begin
    // Сначала статистическая наив-Байес модель (общий экземпляр, веса
    // читаются с диска один раз за сессию), затем эвристика
    NB := TScriptLanguageClassifier.Shared.PredictLanguage(AContent);
    if IsSupportedSnippetLanguage(NB) then
        Exit(NB);
    Result := DetectSnippetLanguage(AContent);
end;

procedure TAddEditSnippetForm.tmrLangDetectTimer(Sender: TObject);
var
    Detected: string;
begin
    FLangTimer.Enabled := False;
    if FSuppressDetect or FLangLocked then
        Exit;

    // Одиночные правки и опечатки не должны переключать язык: детект идёт
    // только при накопленном существенном изменении относительно последнего замера
    if not ShouldRedetectSnippetLanguage(FDetectBaselineText, mContent.Text) then
        Exit;

    Detected := DetectSnippetLanguageSmart(mContent.Text);
    FDetectBaselineText := mContent.Text;
    if (Detected <> '') and (Detected <> FCurrentLanguage) then
        ApplySnippetLanguage(Detected);
end;

procedure TAddEditSnippetForm.SyncLanguageCombo;
var
    I: Integer;
    Langs: TArray<string>;
begin
    FLangSyncing := True;
    try
        if cbLanguage.Items.Count = 0 then
        begin
            Langs := TSynHighlighterFactory.SupportedLanguages;
            for I := 0 to High(Langs) do
                cbLanguage.Items.AddObject(TSynHighlighterFactory.DisplayName(Langs[I]), TObject(IntPtr(I)));
        end;

        cbLanguage.ItemIndex := -1;
        for I := 0 to High(SNIPPET_LANGUAGE_IDS) do
            if SNIPPET_LANGUAGE_IDS[I] = FCurrentLanguage then
            begin
                cbLanguage.ItemIndex := I;
                Break;
            end;
    finally
        FLangSyncing := False;
    end;
end;

procedure TAddEditSnippetForm.UpdateAutoLanguageCheck;
begin
    FLangSyncing := True;
    try
        chkAutoLanguage.Checked := not FLangLocked;
    finally
        FLangSyncing := False;
    end;
end;

procedure TAddEditSnippetForm.chkAutoLanguageClick(Sender: TObject);
begin
    if FLangSyncing or FSuppressDetect then
        Exit;

    if chkAutoLanguage.Checked then
    begin
        // Пользователь вернул автоопределение: снимаем замок и сразу пробуем
        FLangLocked := False;
        FDetectBaselineText := '';
        FLangTimer.Enabled := False;
        tmrLangDetectTimer(nil);
    end
    else
        FLangLocked := True;
    DraftTouch(Sender);
end;

procedure TAddEditSnippetForm.cbIgnoreSecurityChecksClick(Sender: TObject);
begin
    if FSuppressSecurityConfirm then
        Exit;

    // Если пользователь снимает галочку, нам подтверждение не нужно — просто выходим
    if not cbIgnoreSecurityChecks.Checked then
        Exit;

    // Если пользователь выбрал "Нет" (отказался):
    if not MessagesHandler.AskWarning(
        TUIStateLoader.GetMessage('AddEditSnippet.SecurityWarningText'),
        TUIStateLoader.GetMessage('Common.Warning')
    ) then begin
        // Возвращаем состояние компонента назад без вызова зацикливания
        cbIgnoreSecurityChecks.Checked := False;
    end else begin
        bOK.Enabled := True;
    end;

    // После валидации чекбокса принудительно пересчитываем статус кнопок
    tmrSecurityScanTimer(nil);
    DraftTouch(Sender);
end;

{$IFNDEF SSK_NO_AI}
procedure TAddEditSnippetForm.PopulateHubs;
var
    I: Integer;
begin
    cbAIHub.Items.BeginUpdate;
    try
        cbAIHub.Clear;
        for I := 0 to AppContext.SettingsManager.Data.AISettings.Count - 1 do
        begin
            // Сохраняем индекс хаба прямо в объект (без выделения памяти)
            cbAIHub.Items.AddObject(AppContext.SettingsManager.Data.AISettings[I].Name, TObject(IntPtr(I)));
        end;
    finally
        cbAIHub.Items.EndUpdate;
    end;

    // Если хабы есть, выбираем первый и сразу заполняем список моделей для него
    if cbAIHub.Items.Count > 0 then
    begin
        cbAIHub.ItemIndex := 0;
        PopulateModels(0);
    end;
end;
{$ENDIF}

procedure TAddEditSnippetForm.ebCategorySearchChange(Sender: TObject);
begin
    if (Length((Sender as TEdit).Text) < 3) then
        Exit;
end;

class function TAddEditSnippetForm.ExecuteAdd(Owner: TComponent; AppContext: IAppContext; CategoryID, UserID: Integer): Boolean;
var
    Frm: TAddEditSnippetForm;
    NewSnippet: TSnippetDTO;
begin
    // Индикатор с момента клика и до фактического показа формы
    // (скрывается в TBaseForm.DoShownOnScreen при первом показе)
    TUIBusyIndicator.Show(Owner as TCustomForm, TUIStateLoader.GetMessage('Common.PreparingForm'));
    try
        // Используем локальную переменную Frm, а не глобальную форму!
        Frm := TAddEditSnippetForm.Create(Owner);
        try
            Frm.Initialize(AppContext);
            Frm.CategoryID := CategoryID;
            Frm.UserID := UserID;

            NewSnippet := Default(TSnippetDTO);
            Frm.Prepare(False, NewSnippet, CategoryID, UserID);

            Frm.WarmUpPaint;
            Frm.PrepareGuardedShow;

            Result := (Frm.ShowModal = mrOk);
        finally
            Frm.Free;
        end;
    finally
        TUIBusyIndicator.Hide;
    end;
end;

{$IFNDEF SSK_NO_AI}
procedure TAddEditSnippetForm.ExecuteAICommand;
var
    Instruction, CodeContext: string;
    IsSelection: Boolean;
begin
    Instruction := string(mAIPrompt.Text).Trim;
    if Instruction.IsEmpty then Exit;

    IsSelection := mContent.SelText <> '';
    if IsSelection then
        CodeContext := mContent.SelText
    else
        CodeContext := mContent.Text;

    if not ConfirmAIContext(CodeContext) then
        Exit;

    RunAITask(Instruction, CodeContext,
        procedure(Raw: string)
        var
            NewCode: string;
        begin
            NewCode := TAITextCleaner.ExtractPureCode(Raw);
            mContent.BeginUpdate;
            try
                if IsSelection then
                    mContent.SelText := NewCode
                else
                begin
                    if (mContent.Text <> '') and (mContent.CaretX > 1) then
                        NewCode := sLineBreak + NewCode;
                    mContent.SelText := NewCode;
                end;
            finally
                mContent.EndUpdate;
            end;
            mContent.SetFocus;
        end);
end;

function TAddEditSnippetForm.BuildAIService: IAIService;
var
    HubIdx, ModIdx: Integer;
    SelectedAI: TAIItem;
    KeyBytes: TBytes;
begin
    Result := nil;
    if (cbAIHub.ItemIndex < 0) or (cbAIModel.ItemIndex < 0) then
    begin
        MessagesHandler.ShowError(TUIStateLoader.GetMessage('AddEditSnippet.AIChooseModelError'));
        Exit;
    end;

    HubIdx := Integer(IntPtr(cbAIHub.Items.Objects[cbAIHub.ItemIndex]));
    ModIdx := Integer(IntPtr(cbAIModel.Items.Objects[cbAIModel.ItemIndex]));
    SelectedAI := AppContext.SettingsManager.Data.AISettings[HubIdx].Items[ModIdx];

    KeyBytes := UnprotectSecretToBytes(SelectedAI.APIKey);
    try
        Result := TYandexAIService.Create(
            TEncoding.UTF8.GetString(KeyBytes),
            SelectedAI.Folder,
            SelectedAI.Model,
            SelectedAI.Agent
        );
    finally
        WipeSecretBytes(KeyBytes);
    end;
end;

function TAddEditSnippetForm.ConfirmAIContext(
    const AContext: string): Boolean;
var
    WarningReason: string;
begin
    // "Доверенный" режим: пользователь уже взял проверку на себя
    if cbIgnoreSecurityChecks.Checked then
        Exit(True);

    Result := False;

    // Перед отправкой контекста во внешний AI просим явного подтверждения,
    // если в коде найдены потенциально чувствительные данные
    if AppContext.SecurityScanner.HasSensitiveData(AContext, WarningReason) then
        if not MessagesHandler.AskWarning(
            TUIStateLoader.GetMessage('Security.SensitiveDataFound', [WarningReason]),
            TUIStateLoader.GetMessage('Common.Warning')
        ) then
            Exit;

    Result := True;
end;

procedure TAddEditSnippetForm.SetAIBusyState(const ABusy: Boolean);
begin
    bAITitle.Enabled := not ABusy;
    bAITags.Enabled := not ABusy;
    bAIExplain.Enabled := not ABusy;
    mAIPrompt.Enabled := not ABusy;
    bAICancel.Visible := ABusy;
    pbLoading.Visible := ABusy;
    if not ABusy then
    begin
        pAIStatus.Visible := False;
        pAIStatus.Caption := ' ';
    end;
end;

procedure TAddEditSnippetForm.RunAITask(const AInstruction, AContext: string;
    const AOnResult: TProc<string>);
begin
    if FAIInProgress then Exit;

    FAIService := BuildAIService;
    if FAIService = nil then Exit;

    FIsAICanceled := False;
    FAIInProgress := True;
    SetAIBusyState(True);
    pAIStatus.Caption := TUIStateLoader.GetMessage(
        'AddEditSnippet.AIRequestRunning', [cbAIModel.Text]);
    pAIStatus.Visible := True;

    FAIThread := TThread.CreateAnonymousThread(
        procedure
        var
            TaskResult, ErrorMsg: string;
        begin
            try
                TaskResult := FAIService.AskAssistant(AInstruction, AContext);
            except
                on E: Exception do
                    ErrorMsg := E.Message;
            end;

            if FIsAICanceled then Exit;

            TThread.Synchronize(nil, TThreadProcedure(
                procedure
                begin
                    FAIInProgress := False;

                    if FIsAICanceled then Exit;

                    SetAIBusyState(False);
                    pAIOverlay.Visible := False;

                    if ErrorMsg <> '' then
                        MessagesHandler.ShowError(TUIStateLoader.GetMessage('Common.GeneralError', [ErrorMsg]))
                    else if Assigned(AOnResult) then
                        AOnResult(TaskResult);
                end));
        end);
    FAIThread.FreeOnTerminate := False;
    FAIThread.OnTerminate := AIThreadTerminated;
    FAIThread.Start;
end;

procedure TAddEditSnippetForm.bAICancelClick(Sender: TObject);
begin
    if not FAIInProgress then Exit;

    FIsAICanceled := True;
    if Assigned(FAIThread) then
    begin
        FAIThread.OnTerminate := nil;
        TThread.RemoveQueuedEvents(FAIThread);
        FAIThread.WaitFor;
        FreeAndNil(FAIThread);
    end;

    FAIInProgress := False;
    SetAIBusyState(False);
    pAIOverlay.Visible := False;
    mContent.SetFocus;
end;

procedure TAddEditSnippetForm.bAITitleClick(Sender: TObject);
begin
    if not ConfirmAIContext(mContent.Text) then
        Exit;

    RunAITask(
        TUIStateLoader.GetMessage('AI.AutoTitle.Instruction'),
        mContent.Text,
        procedure(Raw: string)
        var
            TitleText: string;
        begin
            TitleText := TAITextCleaner.ExtractOneLine(Raw, 200);
            if TitleText = '' then
                MessagesHandler.ShowInfo(TUIStateLoader.GetMessage('AI.EmptyAnswer'))
            else
            begin
                ebTitle.Text := TitleText;
                ebTitle.SetFocus;
            end;
        end);
end;

procedure TAddEditSnippetForm.bAITagsClick(Sender: TObject);
var
    Context: string;
begin
    Context := mContent.Text;
    if string(ebTitle.Text).Trim <> '' then
        Context := 'Title: ' + ebTitle.Text + sLineBreak + sLineBreak + Context;

    if not ConfirmAIContext(Context) then
        Exit;

    RunAITask(
        TUIStateLoader.GetMessage('AI.AutoTags.Instruction'),
        Context,
        procedure(Raw: string)
        begin
            ApplySuggestedTags(TAITextCleaner.ExtractTagSuggestions(Raw, 7, 32));
        end);
end;

procedure TAddEditSnippetForm.bAIExplainClick(Sender: TObject);
begin
    if not ConfirmAIContext(mContent.Text) then
        Exit;

    RunAITask(
        TUIStateLoader.GetMessage('AI.Explain.Instruction'),
        mContent.Text,
        procedure(Raw: string)
        var
            Explanation: string;
        begin
            Explanation := Trim(Raw);
            if Explanation = '' then
                MessagesHandler.ShowInfo(TUIStateLoader.GetMessage('AI.EmptyAnswer'))
            else
            begin
                if string(mComment.Text).Trim <> '' then
                    mComment.Text := TrimRight(mComment.Text) + sLineBreak +
                        sLineBreak + Explanation
                else
                    mComment.Text := Explanation;
                mComment.SetFocus;
            end;
        end);
end;
{$ENDIF}

{$IFNDEF SSK_NO_AI}
procedure TAddEditSnippetForm.ApplySuggestedTags(
    const Suggestions: TArray<string>);
var
    I, Added, Skipped: Integer;
    S: string;
    SkippedNames: TStringList;
    Found: Boolean;
    Item: TListItem;
begin
    if Length(Suggestions) = 0 then
    begin
        MessagesHandler.ShowInfo(TUIStateLoader.GetMessage('AI.EmptyAnswer'));
        Exit;
    end;

    SkippedNames := TStringList.Create;
    try
        Added := 0;
        Skipped := 0;
        lvAllTags.Items.BeginUpdate;
        lvSelectedTags.Items.BeginUpdate;
        try
            for S in Suggestions do
            begin
                Found := False;
                for I := 0 to lvSelectedTags.Items.Count - 1 do
                    if SameText(lvSelectedTags.Items[I].Caption, S) then
                    begin
                        Found := True;
                        Break;
                    end;
                if Found then
                    Continue;

                for I := 0 to lvAllTags.Items.Count - 1 do
                    if SameText(lvAllTags.Items[I].Caption, S) then
                    begin
                        Item := lvSelectedTags.Items.Add;
                        Item.Caption := lvAllTags.Items[I].Caption;
                        Item.Data := lvAllTags.Items[I].Data;
                        lvAllTags.Items.Delete(I);
                        Inc(Added);
                        Found := True;
                        Break;
                    end;
                if not Found then
                begin
                    SkippedNames.Add(S);
                    Inc(Skipped);
                end;
            end;
        finally
            lvSelectedTags.Items.EndUpdate;
            lvAllTags.Items.EndUpdate;
        end;

        if (Added = 0) and (Skipped > 0) then
            MessagesHandler.ShowInfo(TUIStateLoader.GetMessage(
                'AddEditSnippet.AITagsSkipped', [Added, SkippedNames.CommaText]));
    finally
        SkippedNames.Free;
    end;
end;
{$ENDIF}

class function TAddEditSnippetForm.ExecuteEdit(Owner: TComponent; AppContext: IAppContext; var SnippetToEdit: TSnippetDTO): Boolean;
var
    Frm: TAddEditSnippetForm;
begin
    // Индикатор с момента клика и до фактического показа формы
    // (скрывается в TBaseForm.DoShownOnScreen при первом показе)
    TUIBusyIndicator.Show(Owner as TCustomForm, TUIStateLoader.GetMessage('Common.PreparingForm'));
    try
        Frm := TAddEditSnippetForm.Create(Owner);
        try
            Frm.LockDrawing;  // Попытка уменьшить мерцание формы со стилями VCL
            try
                Frm.Initialize(AppContext);
                Frm.Prepare(True, SnippetToEdit, SnippetToEdit.CategoryID, SnippetToEdit.UserID);
            finally
                Frm.UnlockDrawing;  // Попытка уменьшить мерцание формы со стилями VCL
            end;
            Frm.WarmUpPaint;
            Frm.PrepareGuardedShow;

            Result := (Frm.ShowModal = mrOk) or Frm.Restored;
        finally
            Frm.Free;
        end;
    finally
        TUIBusyIndicator.Hide;
    end;
end;

procedure TAddEditSnippetForm.FormClose(Sender: TObject; var Action: TCloseAction);
begin
{$IFNDEF SSK_NO_AI}
    // Сигнализируем фоновому потоку, что форма закрывается и UI трогать нельзя
    FIsAICanceled := True;
{$ENDIF}
end;

{$IFNDEF SSK_NO_AI}
procedure TAddEditSnippetForm.FormCloseQueryAI(Sender: TObject; var CanClose: Boolean);
begin
    // Фоновый AI-поток захватывает Self и через Synchronize трогает контролы:
    // закрытие формы во время запроса = обращение к освобождённой форме
    CanClose := not FAIInProgress;
    if not CanClose then
        MessageBeep(MB_ICONWARNING)
    else if (ModalResult <> mrOk) and IsSnippetChanged then
    begin
        CanClose := Application.MessageBox(
            PChar(TUIStateLoader.GetMessage('AddEditSnippet.CloseConfirmText')),
            PChar(TUIStateLoader.GetMessage('Common.Warning')),
            MB_YESNO) <> IDNO;
        if CanClose then
            DeleteCurrentDraft;
    end;
end;
{$ENDIF}

procedure TAddEditSnippetForm.FormCreate(Sender: TObject);
begin
    FFirstShow := True;
    FWasSecuritySafe := True;
    KeyPreview := True;
    OnKeyDown := FormKeyDown;

    ebTitle.EnableHintText := True;
    ebTitle.HintText := TUIStateLoader.GetMessage('AddEditSnippet.EnterSnippetTextHere');

    FIsEditMode := False;
    FSnippet := Default(TSnippetDTO);

    lvSelectedTags.StateImages := MainFormUI.MainForm.vilTags;
    lvAllTags.StateImages := MainFormUI.MainForm.vilTags;

    SynCompletionProposal.Options := SynCompletionProposal.Options + [scoUseInsertList];

    // Закрытие блокируется, пока выполняется AI-запрос (см. FormCloseQueryAI);
    // в корпоративном билде AI-код исключён, работает штатный CloseQuery
{$IFNDEF SSK_NO_AI}
    OnCloseQuery := FormCloseQueryAI;
{$ENDIF}

    FDraftSuspend := False;
    FDraftRestoreDone := False;
    ebTitle.OnChange := DraftTouch;
    mComment.OnChange := DraftTouch;

{$IFDEF SSK_NO_AI}
    // Корпоративный билд: AI-панель и связанные контролы скрываются
    pAIOverlay.Visible := False;
    bAISettings.Visible := False;
    cbAIHub.Visible := False;
    cbAIModel.Visible := False;
    nAI.Visible := False;
{$ENDIF}
end;

procedure TAddEditSnippetForm.FormShow(Sender: TObject);
begin
    // Вся тяжелая работа уже выполнена в памяти
    tmrReloadCommands.Enabled := True;
    ebTitle.SetFocus;
end;

procedure TAddEditSnippetForm.DoShownOnScreen;
begin
    inherited;
    TryRestoreDraft;
end;

function TAddEditSnippetForm.GetSnippet: TSnippetDTO;
begin
    Result := FSnippet;
end;

procedure TAddEditSnippetForm.Loaded;
begin
    inherited;
end;

procedure TAddEditSnippetForm.lvAllTagsDblClick(Sender: TObject);
var
    SrcLV, DstLV: TListView;
    Item, NewItem: TListItem;
begin
    SrcLV := Sender as TListView;
    if SrcLV = lvAllTags then
        DstLV := lvSelectedTags
    else
        DstLV := lvAllTags;

    if (DstLV = lvSelectedTags) and (lvSelectedTags.Items.Count >= MAX_SNIPPET_TAGS) then
    begin
        MessagesHandler.ShowWarning(
            TUIStateLoader.GetMessage('Tag.MaxSnippetTagsReached', [MAX_SNIPPET_TAGS]));
        Exit;
    end;

    Item := SrcLV.Selected;
    if Assigned(Item) then
    begin
        SrcLV.Items.BeginUpdate;
        DstLV.Items.BeginUpdate;
        try
            NewItem := DstLV.Items.Add;
            NewItem.Caption := Item.Caption;
            NewItem.Data := Item.Data;
            NewItem.StateIndex := Item.StateIndex;
            Item.Delete;
        finally
            SrcLV.Items.EndUpdate;
            DstLV.Items.EndUpdate;
        end;
    end;
    DraftTouch(Sender);
end;

procedure TAddEditSnippetForm.lvAllTagsDragDrop(Sender, Source: TObject; X, Y: Integer);
var
    SrcLV, DstLV: TListView;
    Item, NewItem: TListItem;
    I: Integer;
    ItemsToMove: TList<TListItem>;
begin
    SrcLV := Source as TListView;
    DstLV := Sender as TListView;

    if SrcLV = DstLV then
        Exit;

    ItemsToMove := TList<TListItem>.Create;
    try
        for i := 0 to SrcLV.Items.Count - 1 do
            if SrcLV.Items[i].Selected then
                ItemsToMove.Add(SrcLV.Items[i]);

        if (DstLV = lvSelectedTags)
            and (DstLV.Items.Count + ItemsToMove.Count > MAX_SNIPPET_TAGS) then
        begin
            MessagesHandler.ShowWarning(
                TUIStateLoader.GetMessage('Tag.MaxSnippetTagsReached', [MAX_SNIPPET_TAGS]));
            Exit;
        end;

        SrcLV.Items.BeginUpdate;
        DstLV.Items.BeginUpdate;
        try
            for Item in ItemsToMove do
            begin
                NewItem := DstLV.Items.Add;
                NewItem.Caption := Item.Caption;
                NewItem.Data := Item.Data;
                if DstLV = lvSelectedTags then
                    NewItem.StateIndex := 1
                else
                    NewItem.StateIndex := 0;
            end;

            for i := ItemsToMove.Count - 1 downto 0 do
                ItemsToMove[i].Delete;
        finally
            SrcLV.Items.EndUpdate;
            DstLV.Items.EndUpdate;
        end;
    finally
        ItemsToMove.Free;
    end;
    DraftTouch(Sender);
end;

procedure TAddEditSnippetForm.lvAllTagsDragOver(Sender, Source: TObject; X, Y: Integer; State: TDragState; var Accept: Boolean);
begin
    Accept := (Source = lvAllTags) or (Source = lvSelectedTags);
    if Sender = Source then
        Accept := False;
end;

procedure TAddEditSnippetForm.lvAllTagsMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
    LV: TListView;
    Item: TListItem;
begin
    if Button = mbLeft then
    begin
        LV := Sender as TListView;
        Item := LV.GetItemAt(X, Y);
        if Assigned(Item) then
        begin
            if not Item.Selected then
            begin
                if not (ssCtrl in Shift) then
                    LV.ClearSelection;
                Item.Selected := True;
            end;
            LV.BeginDrag(False, 5);
        end;
    end;
end;

procedure TAddEditSnippetForm.mAIPromptKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
{$IFDEF SSK_NO_AI}
    // В корпоративном билде оверлей не показывается, обработчик недостижим
    Key := 0;
{$ELSE}
    if Key = VK_ESCAPE then
    begin
        pAIOverlay.Visible := False;
        mContent.SetFocus;
        Key := 0;
    end
    else if (Key = VK_RETURN) and (Shift = []) then
    begin
        ExecuteAICommand;
        Key := 0;
    end;
{$ENDIF}
end;

procedure TAddEditSnippetForm.mContentChange(Sender: TObject);
begin
    // Сбрасываем таймер при каждом изменении текста.
    // Сканер сработает только когда пользователь остановится на 400 мс.
    tmrSecurityScan.Enabled := False;
    tmrSecurityScan.Enabled := True;

    if Assigned(FMacroCards) then
    begin
        FMacroCards.Rescan;
        if Assigned(FCardPlugin) then
            FCardPlugin.SelectedCard := FMacroCards.TokenAtBufferPos(mContent.CaretXY);
    end;

    // Перезапуск дебаунса автоопределения языка: таймер сработает через
    // 1 c после последней правки, но пересчёт будет только при существенном изменении
    FLangTimer.Enabled := False;
    if not FLangLocked and not FSuppressDetect then
        FLangTimer.Enabled := True;

    DraftTouch(Sender);
end;

procedure TAddEditSnippetForm.mContentStatusChange(Sender: TObject; Changes: TSynStatusChanges);
begin
    if Changes * [scAll, scCaretX, scCaretY] <> [] then
        UpdateSelectedCard;
end;

procedure TAddEditSnippetForm.mContentMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
    DC: TDisplayCoord;
    BP: TBufferCoord;
    OnCard: Boolean;
    ScreenPt: TPoint;
begin
    if Button = mbLeft then
    begin
        if FDragActive then
        begin
            FinishCardDrag;
            mContent.Cursor := FSaveDragCursor;
            mContent.Invalidate;
        end;
        mContent.SuppressMouseSelection := False;
        FDragActive := False;
        FDragCard := -1;
        FDragDropOffset := -1;
        Exit;
    end;

    if Button <> mbRight then
        Exit;
    if not Assigned(FMacroCards) then
        Exit;

    DC := mContent.PixelsToNearestRowColumn(X, Y);
    BP := mContent.DisplayToBufferPos(DC);
    OnCard := FMacroCards.TokenAtBufferPos(BP) >= 0;

    if OnCard then
        mContent.CaretXY := BP;

    UpdateMacroCardMenuVisibility(OnCard);

    ScreenPt := mContent.ClientToScreen(Point(X, Y));
    pmMacroCard.Popup(ScreenPt.X, ScreenPt.Y);
end;

procedure TAddEditSnippetForm.mContentMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
    BP: TBufferCoord;
begin
    FDragActive := False;
    FDragCard := -1;
    FDragDropOffset := -1;
    mContent.SuppressMouseSelection := False;
    if Assigned(FCardPlugin) then
        FCardPlugin.DragActive := False;
    if (Button <> mbLeft) or (not Assigned(FMacroCards)) then
        Exit;

    BP := mContent.DisplayToBufferPos(mContent.PixelsToNearestRowColumn(X, Y));
    FDragCard := FMacroCards.TokenAtBufferPos(BP);
    if (FDragCard >= 0) and (ssCtrl in Shift) then
    begin
        FDragActive := True;
        if Assigned(FCardPlugin) then
            FCardPlugin.DragActive := True;
        FSaveDragCursor := mContent.Cursor;
        mContent.Cursor := crDrag;
        mContent.SuppressMouseSelection := True;
        if mContent.CanFocus then
            mContent.SetFocus;
    end;
end;

procedure TAddEditSnippetForm.mContentMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
    BP: TBufferCoord;
    DropOffset: Integer;
begin
    if (not Assigned(FMacroCards)) or (not Assigned(FCardPlugin)) then
        Exit;

    if not FDragActive then
        Exit;

    // Кнопку или Ctrl отпустили вне окна - отменяем перенос
    if [ssLeft, ssCtrl] * Shift <> [ssLeft, ssCtrl] then
    begin
        FDragActive := False;
        FDragCard := -1;
        FDragDropOffset := -1;
        FCardPlugin.DropOffset := -1;
        FCardPlugin.DragActive := False;
        mContent.Cursor := FSaveDragCursor;
        mContent.Invalidate;
        Exit;
    end;

    BP := mContent.DisplayToBufferPos(mContent.PixelsToNearestRowColumn(X, Y));
    DropOffset := FMacroCards.SnapOffsetFromBufferPos(BP);
    FDragDropOffset := DropOffset;
    if FCardPlugin.DropOffset <> DropOffset then
    begin
        FCardPlugin.DropOffset := DropOffset;
        FCardPlugin.DropValid := FMacroCards.CardMoveDropValid(FDragCard, DropOffset);
        if FCardPlugin.DropValid then
            mContent.Cursor := crDrag
        else
            mContent.Cursor := crNoDrop;
        mContent.Invalidate;
    end;
end;

procedure TAddEditSnippetForm.mContentMouseCursor(Sender: TObject; const aLineCharPos: TBufferCoord; var aCursor: TCursor);
begin
    if FDragActive or (Mouse.Capture <> 0) then
        Exit;
    if Assigned(FMacroCards) and (FMacroCards.TokenAtBufferPos(aLineCharPos) >= 0) then
        aCursor := crArrow;
end;

procedure TAddEditSnippetForm.FinishCardDrag;
var
    Move: TMacroCardMove;
    SrcStart, SrcEnd: TBufferCoord;
    NewCardPos: Integer;
begin
    if Assigned(FCardPlugin) then
    begin
        FCardPlugin.DropOffset := -1;
        FCardPlugin.DragActive := False;
    end;

    if (not Assigned(FMacroCards)) or (FDragCard < 0) or (FDragDropOffset < 0) then
        Exit;

    Move := FMacroCards.PrepareCardMove(FDragCard, FDragDropOffset);
    if not Move.Valid then
        Exit;

    // Координаты удаления - в исходном тексте
    SrcStart := FMacroCards.BufferPosFromOffset(Move.SrcOffset);
    SrcEnd := FMacroCards.BufferPosFromOffset(Move.SrcOffset + Move.TokenLen);

    mContent.BeginUndoBlock;
    try
        mContent.BlockBegin := SrcStart;
        mContent.BlockEnd := SrcEnd;
        mContent.SelText := '';
        // Позиция вставки - уже в тексте после удаления
        mContent.CaretXY := mContent.CharIndexToRowCol(Move.InsertOffset, #10);
        mContent.SelText := Move.TokenText;
    finally
        mContent.EndUndoBlock;
    end;

    FMacroCards.Rescan;
    NewCardPos := FMacroCards.TokenAtOffset(Move.InsertOffset);
    if NewCardPos >= 0 then
        GotoMacroCard(NewCardPos);
end;

procedure TAddEditSnippetForm.mContentDblClick(Sender: TObject);
begin
    if not Assigned(FMacroCards) then
        Exit;

    if FMacroCards.TokenAtBufferPos(mContent.CaretXY) >= 0 then
        EditMacroCard(FMacroCards.TokenAtBufferPos(mContent.CaretXY));
end;

procedure TAddEditSnippetForm.SetupMacroCards;

    procedure AddCardItem(const MsgKey: string; AHandler: TNotifyEvent; AShortCut: TShortCut; AOnCardOnly: Boolean);
    var
        Item: TMenuItem;
    begin
        Item := TMenuItem.Create(pmMacroCard);
        Item.Caption := TUIStateLoader.GetMessage(MsgKey);
        Item.ShortCut := AShortCut;
        Item.OnClick := AHandler;
        Item.Tag := Ord(AOnCardOnly);
        pmMacroCard.Items.Add(Item);
    end;

    procedure AddInsertItem(const MsgKey, Template: string);
    var
        Item: TMenuItem;
    begin
        Item := TMenuItem.Create(pmMacroInsert);
        Item.Caption := TUIStateLoader.GetMessage(MsgKey);
        Item.OnClick := miInsTemplateClick;
        Item.Tag := FInsertTemplates.Add(Template);
        pmMacroInsert.Items.Add(Item);
    end;

    procedure AddCardNavKey(AKey: Word; AShift: TShiftState; ACommand: TSynEditorCommand);
    var
        Stroke: TSynEditKeyStroke;
    begin
        Stroke := mContent.Keystrokes.Add;
        Stroke.Key := AKey;
        Stroke.Shift := AShift;
        Stroke.Command := ACommand;
    end;

begin
    FMacroCards := TMacroCardController.Create(mContent.Lines);
    FCardPlugin := TMacroCardPlugin.Create(mContent, FMacroCards);
    mContent.OnProcessUserCommand := mContentProcessUserCommand;
    AddCardNavKey(VK_RIGHT, [ssCtrl, ssAlt], ecCardNext);
    AddCardNavKey(VK_LEFT, [ssCtrl, ssAlt], ecCardPrev);
    AddCardNavKey(VK_DOWN, [ssCtrl, ssAlt], ecCardNextLine);
    AddCardNavKey(VK_UP, [ssCtrl, ssAlt], ecCardPrevLine);
    // Красные подчёркивания под секретами, найденными сканером
    FSecurityPlugin := TSecurityMarkerPlugin.Create(mContent);
    mContent.OnMouseCursor := mContentMouseCursor;
    FInsertTemplates := TStringList.Create;

    pmMacroCard.Items.Clear;
    AddCardItem('Macro.CardEdit', miCardEditClick, ShortCut(VK_F2, []), True);
    AddCardItem('Macro.CardDuplicate', miCardDuplicateClick, ShortCut(Ord('D'), [ssCtrl, ssShift]), True);
    AddCardItem('Macro.CardDelete', miCardDeleteClick, ShortCut(VK_DELETE, [ssCtrl]), True);
    AddCardItem('Macro.CardCopy', miCardCopyClick, ShortCut(Ord('C'), [ssCtrl, ssShift]), True);
    AddCardItem('Macro.CardPaste', miEditPasteClick, ShortCut(Ord('V'), [ssCtrl, ssShift]), True);
    AddCardItem('Common.Copy', miEditCopyClick, ShortCut(Ord('C'), [ssCtrl]), False);
    AddCardItem('Common.Cut', miEditCutClick, ShortCut(Ord('X'), [ssCtrl]), False);
    AddCardItem('Common.Paste', miEditPasteClick, ShortCut(Ord('V'), [ssCtrl]), False);

    pmMacroInsert.Items.Clear;
    AddInsertItem('Macro.InsertSleep', '{SLEEP 500}');
    AddInsertItem('Macro.InsertEnter', '{ENTER}');
    AddInsertItem('Macro.InsertKey', '{SENDKEY CTRL+C}');
    AddInsertItem('Macro.InsertInput', Format('{INPUT %s}', [TUIStateLoader.GetMessage('MacroBuilder.DefaultParamName')]));
    AddInsertItem('Macro.InsertValue', '{DATETIME}');
    AddInsertItem('Macro.InsertClearLine', '{CLEAR_LINE}');
    AddInsertItem('Macro.InsertKeyDelay', '{KEYDELAY 100}');
    AddInsertItem('Macro.InsertLocalCmd', '{LOCAL:CMD:SINGLE|echo Hello from cmd:LOCAL}');
    AddInsertItem('Macro.InsertLocalPS', '{LOCAL:PS:SINGLE|Get-Date -Format yyyy-MM-dd:LOCAL}');

    mContent.OnStatusChange := mContentStatusChange;
    mContent.OnMouseDown := mContentMouseDown;
    mContent.OnMouseMove := mContentMouseMove;
    mContent.OnMouseUp := mContentMouseUp;
    mContent.OnDblClick := mContentDblClick;

    FDragCard := -1;
    FDragActive := False;
    FDragDropOffset := -1;

    FMacroCards.Rescan;
    FCardPlugin.SelectedCard := -1;
end;

procedure TAddEditSnippetForm.UpdateSelectedCard;
var
    NewSel: Integer;
begin
    if not Assigned(FMacroCards) then
        Exit;

    FMacroCards.Rescan;
    NewSel := FMacroCards.TokenAtBufferPos(mContent.CaretXY);
    if Assigned(FCardPlugin) and (FCardPlugin.SelectedCard <> NewSel) then
    begin
        FCardPlugin.SelectedCard := NewSel;
        mContent.Invalidate;
    end;
    UpdateStatusBar;
end;

procedure TAddEditSnippetForm.UpdateStatusBar;
var
    Count, CardPos: Integer;
    Counter: string;
begin
    if not Assigned(FMacroCards) then
    begin
        sbBottom.SimpleText := FSecurityStatusText;
        Exit;
    end;

    Count := FMacroCards.CardCount;
    CardPos := FMacroCards.TokenAtBufferPos(mContent.CaretXY);

    if (Count > 0) and (CardPos >= 0) then
        Counter := TUIStateLoader.GetMessage('AddEditSnippet.MacroCounterSel', [CardPos + 1, Count])
    else
        Counter := TUIStateLoader.GetMessage('AddEditSnippet.MacroCounter', [Count]);

    if FSecurityStatusText = '' then
        sbBottom.SimpleText := Counter
    else
        sbBottom.SimpleText := FSecurityStatusText + '   |   ' + Counter;
end;

procedure TAddEditSnippetForm.GotoMacroCard(CardPos: Integer);
var
    Token: TMacroToken;
    StartPos: TBufferCoord;
begin
    if CardPos < 0 then
        Exit;

    Token := FMacroCards.CardToken(CardPos);
    StartPos := FMacroCards.BufferPosFromOffset(Token.StartOffset - 1);
    mContent.CaretXY := StartPos;
    mContent.BlockBegin := StartPos;
    mContent.BlockEnd := FMacroCards.BufferPosFromOffset(Token.StartOffset - 1 + Token.Length);
    mContent.EnsureCursorPosVisible;
end;

procedure TAddEditSnippetForm.InsertMacroTemplate(const Template: string);
var
    Caret, TokenPos: TBufferCoord;
    CardPos: Integer;
begin
    mContent.BeginUndoBlock;
    try
        mContent.SelText := Template;
    finally
        mContent.EndUndoBlock;
    end;

    Caret := mContent.CaretXY;
    TokenPos := Caret;
    if TokenPos.Char > 1 then
        Dec(TokenPos.Char);

    CardPos := FMacroCards.TokenAtBufferPos(TokenPos);
    if CardPos >= 0 then
        EditMacroCard(CardPos)
    else if mContent.CanFocus then
        mContent.SetFocus;
end;

procedure TAddEditSnippetForm.bMacroInsertClick(Sender: TObject);
var
    Pt: TPoint;
begin
    Pt := bMacroInsert.ClientToScreen(Point(0, bMacroInsert.Height));
    pmMacroInsert.Popup(Pt.X, Pt.Y);
end;

procedure TAddEditSnippetForm.bMacroHelpClick(Sender: TObject);
begin
    ShowCustomHelpHtml(
        TUIStateLoader.GetMessage('MacroDoc.Title'),
        TUIStateLoader.GetMessage('MacroDoc.Body') +
        TUIStateLoader.GetMessage('MacroDoc.Local'));
end;

procedure TAddEditSnippetForm.miCardEditClick(Sender: TObject);
var
    Caret: TBufferCoord;
    CardPos: Integer;
begin
    if not Assigned(FMacroCards) then
        Exit;

    Caret := mContent.CaretXY;
    CardPos := FMacroCards.TokenAtBufferPos(Caret);
    if CardPos < 0 then
    begin
        if Caret.Char > 1 then
            Dec(Caret.Char);
        CardPos := FMacroCards.TokenAtBufferPos(Caret);
    end;

    if CardPos < 0 then
        Exit;

    EditMacroCard(CardPos);
end;

procedure TAddEditSnippetForm.EditMacroCard(CardPos: Integer);
var
    Token: TMacroToken;
    CardText, NewText: string;
    Editor: TMacroCardEditorForm;
begin
    Token := FMacroCards.CardToken(CardPos);
    CardText := Copy(mContent.Lines.Text, Token.StartOffset, Token.Length);

    Editor := TMacroCardEditorForm.Create(nil);
    try
        Editor.Initialize(AppContext);
        Editor.InitializeCard(CardText);

        if Editor.ShowModal = mrOk then
        begin
            NewText := Editor.GetCardText;
            if NewText <> CardText then
            begin
                mContent.BeginUndoBlock;
                try
                    mContent.BlockBegin := FMacroCards.BufferPosFromOffset(Token.StartOffset - 1);
                    mContent.BlockEnd := FMacroCards.BufferPosFromOffset(Token.StartOffset - 1 + Token.Length);
                    mContent.SelText := NewText;
                finally
                    mContent.EndUndoBlock;
                end;
            end;
        end;
    finally
        Editor.Free;
    end;

    UpdateSelectedCard;
    if mContent.CanFocus then
        mContent.SetFocus;
end;

procedure TAddEditSnippetForm.miCardDuplicateClick(Sender: TObject);
var
    CardPos: Integer;
    NewCardPos: Integer;
    Token: TMacroToken;
begin
    CardPos := FMacroCards.TokenAtBufferPos(mContent.CaretXY);
    if CardPos < 0 then
        Exit;

    Token := FMacroCards.CardToken(CardPos);

    mContent.BeginUndoBlock;
    try
        mContent.CaretXY := FMacroCards.BufferPosFromOffset(Token.StartOffset - 1 + Token.Length);
        mContent.SelText := Copy(mContent.Lines.Text, Token.StartOffset, Token.Length);
    finally
        mContent.EndUndoBlock;
    end;

    FMacroCards.Rescan;
    NewCardPos := FMacroCards.TokenAtOffset(Token.StartOffset - 1 + Token.Length);
    if NewCardPos >= 0 then
        GotoMacroCard(NewCardPos);
end;

procedure TAddEditSnippetForm.miCardDeleteClick(Sender: TObject);
var
    CardPos: Integer;
    Token: TMacroToken;
begin
    CardPos := FMacroCards.TokenAtBufferPos(mContent.CaretXY);
    if CardPos < 0 then
        Exit;

    Token := FMacroCards.CardToken(CardPos);

    mContent.BeginUndoBlock;
    try
        mContent.BlockBegin := FMacroCards.BufferPosFromOffset(Token.StartOffset - 1);
        mContent.BlockEnd := FMacroCards.BufferPosFromOffset(Token.StartOffset - 1 + Token.Length);
        mContent.SelText := '';
    finally
        mContent.EndUndoBlock;
    end;
end;

procedure TAddEditSnippetForm.miCardCopyClick(Sender: TObject);
var
    CardPos: Integer;
    Token: TMacroToken;
    Caret: TBufferCoord;
begin
    CardPos := FMacroCards.TokenAtBufferPos(mContent.CaretXY);
    if CardPos < 0 then
        Exit;

    Token := FMacroCards.CardToken(CardPos);
    Caret := mContent.CaretXY;

    mContent.BlockBegin := FMacroCards.BufferPosFromOffset(Token.StartOffset - 1);
    mContent.BlockEnd := FMacroCards.BufferPosFromOffset(Token.StartOffset - 1 + Token.Length);
    mContent.CopyToClipboard;

    mContent.CaretXY := Caret;
end;

procedure TAddEditSnippetForm.miEditCopyClick(Sender: TObject);
begin
    mContent.CopyToClipboard;
end;

procedure TAddEditSnippetForm.miEditCutClick(Sender: TObject);
begin
    mContent.CutToClipboard;
end;

procedure TAddEditSnippetForm.miEditPasteClick(Sender: TObject);
begin
    mContent.PasteFromClipboard;
end;

procedure TAddEditSnippetForm.miInsTemplateClick(Sender: TObject);
var
    Idx: Integer;
begin
    if not (Sender is TMenuItem) then
        Exit;

    Idx := (Sender as TMenuItem).Tag;
    if (Idx < 0) or (Idx >= FInsertTemplates.Count) then
        Exit;

    InsertMacroTemplate(FInsertTemplates[Idx]);
end;

procedure TAddEditSnippetForm.mContentKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
    if (Key = VK_RETURN) and IsAutocompleteVisible then
    begin
        FBlockEnter := True;
        Exit;
    end;
end;

procedure TAddEditSnippetForm.UpdateMacroCardMenuVisibility(AOnCard: Boolean);
var
    I: Integer;
begin
    for I := 0 to pmMacroCard.Items.Count - 1 do
        pmMacroCard.Items[I].Visible := (pmMacroCard.Items[I].Tag <> 0) = AOnCard;
end;

function TAddEditSnippetForm.CardPosAtCaret: Integer;
var
    Caret: TBufferCoord;
begin
    Result := FMacroCards.TokenAtBufferPos(mContent.CaretXY);
    if (Result < 0) and (mContent.CaretXY.Char > 1) then
    begin
        Caret := mContent.CaretXY;
        Dec(Caret.Char);
        Result := FMacroCards.TokenAtBufferPos(Caret);
    end;
end;

function TAddEditSnippetForm.CardInsideAtCaret: Integer;
var
    Caret, Prev: TBufferCoord;
begin
    Result := -1;
    if not Assigned(FMacroCards) then
        Exit;

    Caret := mContent.CaretXY;
    if Caret.Char <= 1 then
        Exit;

    Result := FMacroCards.TokenAtBufferPos(Caret);
    if Result < 0 then
        Exit;

    Prev := Caret;
    Dec(Prev.Char);
    if FMacroCards.TokenAtBufferPos(Prev) <> Result then
        Result := -1;
end;

procedure TAddEditSnippetForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
    CardPos: Integer;
    GoEdit, GoDuplicate, GoDelete, GoCopy, GoPaste: Boolean;
begin
{$IFNDEF SSK_NO_AI}
    // Esc закрывает AI-оверлей независимо от того, где фокус
    if (Key = VK_ESCAPE) and pAIOverlay.Visible and not FAIInProgress then
    begin
        pAIOverlay.Visible := False;
        mContent.SetFocus;
        Key := 0;
        Exit;
    end;
{$ENDIF}

    if not Assigned(FMacroCards) or IsAutocompleteVisible then
        Exit;

    GoEdit := (Shift = []) and (Key = VK_F2);
    GoDuplicate := (Shift = [ssCtrl, ssShift]) and (Key = Ord('D'));
    GoDelete := (Shift = [ssCtrl]) and (Key = VK_DELETE);
    GoCopy := (Shift = [ssCtrl, ssShift]) and (Key = Ord('C'));
    GoPaste := (Shift = [ssCtrl, ssShift]) and (Key = Ord('V'));

    if not (GoEdit or GoDuplicate or GoDelete or GoCopy or GoPaste) then
        Exit;

    if ActiveControl <> mContent then
        Exit;

    CardPos := CardPosAtCaret;
    if CardPos < 0 then
        Exit;

    Key := 0;
    mContent.CaretXY := FMacroCards.BufferPosFromOffset(FMacroCards.CardToken(CardPos).StartOffset - 1);

    if GoEdit then
        miCardEditClick(Sender)
    else if GoDuplicate then
        miCardDuplicateClick(Sender)
    else if GoDelete then
        miCardDeleteClick(Sender)
    else if GoCopy then
        miCardCopyClick(Sender)
    else if GoPaste then
        miEditPasteClick(Sender);
end;

procedure TAddEditSnippetForm.mContentProcessCommand(Sender: TObject; var Command: TSynEditorCommand; var Char: WideChar; Data: Pointer);
var
    CardPos: Integer;
begin
    if FBlockEnter then
    begin
        if (Command = ecLineBreak) or ((Command = ecChar) and (Char = #13)) then
        begin
            Command := ecNone;
            Char := #0;
        end;
        FBlockEnter := False;
        Exit;
    end;

    // Enter на карточке макроса открывает редактор вместо перевода строки
    if (Command = ecLineBreak) or ((Command = ecChar) and (Char = #13)) then
    begin
        CardPos := CardInsideAtCaret;
        if CardPos >= 0 then
        begin
            Command := ecNone;
            Char := #0;
            EditMacroCard(CardPos);
            Exit;
        end;
    end;

    if IsAutocompleteVisible then
    begin
        if (Command = ecUp) or (Command = ecDown) or (Command = ecPageUp) or (Command = ecPageDown) then
        begin
            Command := ecNone;
        end;
    end;
end;

procedure TAddEditSnippetForm.mContentProcessUserCommand(Sender: TObject; var Command: TSynEditorCommand; var Char: WideChar; Data: Pointer);
begin
    if (not Assigned(FMacroCards)) or (FMacroCards.CardCount = 0) then
        Exit;

    case Command of
        ecCardNext:
        begin
            Command := ecNone;
            GotoMacroCard(FMacroCards.Navigate(FCardPlugin.SelectedCard, 1));
        end;
        ecCardPrev:
        begin
            Command := ecNone;
            GotoMacroCard(FMacroCards.Navigate(FCardPlugin.SelectedCard, -1));
        end;
        ecCardNextLine:
        begin
            Command := ecNone;
            GotoMacroCard(FMacroCards.NavigateLine(FCardPlugin.SelectedCard, 1));
        end;
        ecCardPrevLine:
        begin
            Command := ecNone;
            GotoMacroCard(FMacroCards.NavigateLine(FCardPlugin.SelectedCard, -1));
        end;
    end;
end;

{$IFNDEF SSK_NO_AI}
procedure TAddEditSnippetForm.PopulateModels(HubIndex: Integer);
var
    I: Integer;
begin
    cbAIModel.Items.BeginUpdate;
    try
        // Берем модели только из выбранного провайдера
        for I := 0 to AppContext.SettingsManager.Data.AISettings[HubIndex].Items.Count - 1 do
        begin
            cbAIModel.Items.AddObject(AppContext.SettingsManager.Data.AISettings[HubIndex].Items[I].Name, TObject(IntPtr(I)));
        end;
    finally
        cbAIModel.Items.EndUpdate;
    end;

    if cbAIModel.Items.Count > 0 then
        cbAIModel.ItemIndex := 0;
end;
{$ENDIF}

procedure TAddEditSnippetForm.Prepare(IsEditMode: Boolean; const Snippet: TSnippetDTO; CatID, UserID: Integer);
var
    I: Integer;
    SnippetTags: TArray<TTagDTO>;
    AllTags: TArray<TTagDTO>;
    Tag: TTagDTO;
begin
    // Загрузка не должна перебиваться автодетектом от присвоения .Text
    FSuppressDetect := True;
    FDraftSuspend := True;

    // 1. Принимаем входящие данные
    FIsEditMode := IsEditMode;
    FSnippet := Snippet;
    FCategoryID := CatID;
    FUserID := UserID;
    bHistory.Visible := IsEditMode;
    bDiff.Visible := IsEditMode;

{$IFNDEF SSK_NO_AI}
    FIsAICanceled := False;
{$ENDIF}

    // 2. Применяем темы ДО показа на экране
    TSynThemeAdapter.ApplyTheme(mContent);
    TSynThemeAdapter.ApplyTheme(mComment);
{$IFNDEF SSK_NO_AI}
    TSynThemeAdapter.ApplyTheme(mAIPrompt);
{$ENDIF}

    // 3. Заполняем комбобоксы ДО показа (Никаких белых вспышек)
{$IFNDEF SSK_NO_AI}
    PopulateHubs;
{$ENDIF}

    // 4. Заполняем теги и списки
    lvAllTags.Items.BeginUpdate;
    lvSelectedTags.Items.BeginUpdate;
    try
        if Assigned(AppContext.TagService) then
        begin
            AllTags := AppContext.TagService.GetAllTags;
            TUIHelpers.FillTagList(lvAllTags, AllTags);
        end;
        lvSelectedTags.Items.Clear;

        if FIsEditMode then
        begin
            Caption := TUIStateLoader.GetMessage('Snippet.CaptionEdit');

            FOriginalSnippet.Title := FSnippet.Title;
            FOriginalSnippet.Content := FSnippet.Content;
            FOriginalSnippet.Comment := FSnippet.Comment;
            FOriginalSnippet.Tags := '';
            FOriginalSnippet.Language := NormalizeSnippetLanguage(FSnippet.Language);
            FOriginalSnippet.LanguageLocked := FSnippet.LanguageLocked;
            FOriginalSnippet.SecurityIgnore := FSnippet.IsSecurityCheckIgnored;

            ebTitle.Text := FSnippet.Title;
            mContent.Text := FSnippet.Content;
            mComment.Text := FSnippet.Comment;
            FSuppressSecurityConfirm := True;
            try
                cbIgnoreSecurityChecks.Checked := FSnippet.IsSecurityCheckIgnored;
            finally
                FSuppressSecurityConfirm := False;
            end;

            // Автодетект при открытии не запускаем: сохранённый язык всегда
            // приоритетнее, иначе ручной выбор пользователя теряется
            FLangLocked := FSnippet.LanguageLocked;
            FCurrentLanguage := NormalizeSnippetLanguage(FSnippet.Language);
            SyncLanguageCombo;
            UpdateAutoLanguageCheck;
            SetSyntax;

            if Assigned(AppContext.TagService) then
            begin
                SnippetTags := AppContext.TagService.GetSnippetTags(FSnippet.ID);
                for Tag in SnippetTags do
                begin
                    for i := lvAllTags.Items.Count - 1 downto 0 do
                    begin
                        if Integer(lvAllTags.Items[i].Data) = Tag.ID then
                        begin
                            var Item := lvSelectedTags.Items.Add;
                            Item.Caption := Tag.Name;
                            Item.Data := Pointer(Integer(Tag.ID));
                            Item.StateIndex := 1;
                            lvAllTags.Items.Delete(i);

                            FOriginalSnippet.Tags := FOriginalSnippet.Tags + ';' + Tag.Name;
                            Break;
                        end;
                    end;
                end;
            end;
        end
        else
        begin
            Caption := TUIStateLoader.GetMessage('Snippet.CaptionAdd');
            FOriginalSnippet.Title := '';
            FOriginalSnippet.Content := '';
            FOriginalSnippet.Comment := '';
            FOriginalSnippet.Tags := '';
            FOriginalSnippet.SecurityIgnore := False;

            ebTitle.Text := '';
            mContent.Text := '';
            mComment.Text := '';
            FSuppressSecurityConfirm := True;
            try
                cbIgnoreSecurityChecks.Checked := False;
            finally
                FSuppressSecurityConfirm := False;
            end;

            FLangLocked := False;
            FCurrentLanguage := SNIPPET_LANG_BASH;
            SyncLanguageCombo;
            UpdateAutoLanguageCheck;
            SetSyntax;
        end;
    finally
        lvSelectedTags.Items.EndUpdate;
        lvAllTags.Items.EndUpdate;
    end;

    FDetectBaselineText := mContent.Text;
    FSuppressDetect := False;
    FDraftSuspend := False;
end;

procedure TAddEditSnippetForm.SetSyntax;
var
    NewBase: TSynCustomHighlighter;
    NewMulti: TSynMultiSyn;
    Scheme: TScheme;
begin
    NewBase := TSynHighlighterFactory.CreateHighlighter(FCurrentLanguage);

    // Активная секция автодополнения переключается вместе с языком
    if Assigned(FCompletionEngine) then
        FCompletionEngine.SetLanguage(FCurrentLanguage);

    // Plaintext: подсветки нет вообще - редактор рисует текст одним цветом.
    // Обёртка TSynMultiSyn не создаётся; карточки макросов при этом остаются
    // (их отрисовывает TMacroCardPlugin, он от Highlighter не зависит).
    if NewBase = nil then
    begin
        mContent.Highlighter := nil;
        TSynThemeAdapter.ApplyTheme(mContent);

        FreeAndNil(FCurrentMulti);
        FreeAndNil(FCurrentHighlighter);
        Exit;
    end;

    if NewBase is TCustomBashSyn then
    begin
        if Assigned(FCompletionEngine) then
            FCompletionEngine.ExportKeywords(TCustomBashSyn(NewBase).ExtraKeywords);
    end;

    // Обертка TSynMultiSyn: подсветка макросов {INPUT...} поверх любого языка.
    // '{' не считается макросом после '$' (bash ${VAR}) и '@' (PS-хэштаблицы).
    NewMulti := TSynMultiSyn.Create(nil);
    NewMulti.DefaultHighlighter := NewBase;

    Scheme := NewMulti.Schemes.Add as TScheme;
    Scheme.CaseSensitive := True;
    Scheme.StartExpr := LOCAL_MACRO_START_EXPR;
    Scheme.EndExpr := LOCAL_MACRO_END_EXPR;
    Scheme.Highlighter := FMacroBodySyn;
    Scheme.MarkerAttri.Background := clNone;
    Scheme.MarkerAttri.Style := [];

    Scheme := NewMulti.Schemes.Add as TScheme;
    Scheme.CaseSensitive := True;
    Scheme.StartExpr := BuildMacroStartExpr;
    Scheme.EndExpr := MACRO_END_EXPR;
    Scheme.Highlighter := FMacroBodySyn;
    Scheme.MarkerAttri.Background := clNone;
    Scheme.MarkerAttri.Style := [];

    mContent.Highlighter := NewMulti;
    TSynThemeAdapter.ApplyTheme(mContent);

    // Старую пару освобождаем только после подключения новой к редактору
    FreeAndNil(FCurrentMulti);
    FreeAndNil(FCurrentHighlighter);

    FCurrentMulti := NewMulti;
    FCurrentHighlighter := NewBase;
end;

{$IFNDEF SSK_NO_AI}
procedure TAddEditSnippetForm.ShowAIOverlay;
begin
    // Устанавливаем стиль прогресс-бара для красоты
    pbLoading.Style := pbstMarquee;
    pbLoading.MarqueeInterval := 30; // Скорость бара
    pbLoading.Visible := False;

    UpdateAIContextStatus;

    // Просто показываем панель, она уже привязана к форме
    pAIOverlay.Visible := True;
    pAIOverlay.BringToFront;
    mAIPrompt.SetFocus;
end;

procedure TAddEditSnippetForm.UpdateAIContextStatus;
begin
    if mContent.SelText <> '' then
        pAIStatus.Caption := TUIStateLoader.GetMessage(
            'AddEditSnippet.AIContextSelection', [mContent.SelLength])
    else
        pAIStatus.Caption := TUIStateLoader.GetMessage(
            'AddEditSnippet.AIContextWholeSnippet');
    pAIStatus.Visible := True;
end;

function TAddEditSnippetForm.IsAIConfigured: Boolean;
begin
    Result := (cbAIHub.ItemIndex >= 0) and (cbAIModel.ItemIndex >= 0);
end;
{$ENDIF}

procedure TAddEditSnippetForm.SynCompletionProposalExecute(Kind: SynCompletionType; Sender: TObject; var CurrentInput: string; var x, y: Integer; var CanExecute: Boolean);
var
    LineText: string;
begin
    LineText := Copy(mContent.LineText, 1, mContent.CaretX - 1);
    FCompletionEngine.FillProposals(LineText, SynCompletionProposal.ItemList, SynCompletionProposal.InsertList, CanExecute);
end;

procedure TAddEditSnippetForm.tmrReloadCommandsTimer(Sender: TObject);
begin
    if FCompletionEngine.CheckForUpdates then
    begin
        ShowSimpleToast(TUIStateLoader.GetMessage('AddEditSnippet.AutocompleteUpdated'));
        SetSyntax;
    end;
end;

procedure TAddEditSnippetForm.tmrSecurityScanTimer(Sender: TObject);
var
    Security: ISecurityScanner;
    Ranges: TArray<TSecretRange>;
    WarningReason: string;
    IsSafe: Boolean;
begin
    tmrSecurityScan.Enabled := False; // Выключаем таймер, чтобы он не циклил

    // Общий сканер из контекста: его режим определяется настройкой SecurityScanStrict
    Security := AppContext.SecurityScanner;
    Ranges := Security.FindSensitiveRanges(mContent.Text);
    IsSafe := Length(Ranges) = 0;
    if not IsSafe then
        WarningReason := Ranges[0].Reason;

    // Подчёркивания под находками; при "Доверенный" - скрыты
    FSecurityPlugin.Visible := not cbIgnoreSecurityChecks.Checked;
    FSecurityPlugin.SetRanges(Ranges);

    // Обновляем визуальное состояние UI
    UpdateSecurityStatusUI(IsSafe, WarningReason);
end;

procedure TAddEditSnippetForm.UpdateSecurityStatusUI(IsSafe: Boolean; const Reason: string);
begin
    // Если стоит галочка "Игнорировать", то UI всегда разрешает сохранение
    if cbIgnoreSecurityChecks.Checked then
    begin
        FSecurityStatusText := TUIStateLoader.GetMessage('AddEditSnippet.SecurityDisabledStatus');
        bOK.Enabled := True;
        UpdateStatusBar;
        Exit;
    end;

    if IsSafe then
    begin
        FSecurityStatusText := TUIStateLoader.GetMessage('AddEditSnippet.SecuritySafeStatus');
        bOK.Enabled := True;
    end
    else
    begin
        // Найдена угроза, а исключение не настроено
        FSecurityStatusText := TUIStateLoader.GetMessage('AddEditSnippet.SecurityThreatStatus', [Reason]);
        if FWasSecuritySafe then
            ShowSimpleToast(
                TUIStateLoader.GetMessage('AddEditSnippet.SecurityToastFound', [Reason]),
                TUIStateLoader.GetMessage('AddEditSnippet.SecurityToastTitle')
            );
        // Блокируем кнопку сохранения.
        bOK.Enabled := False;
    end;

    FWasSecuritySafe := IsSafe;
    UpdateStatusBar;
end;

end.
