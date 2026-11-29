unit CategoryTreeController;

interface

uses
    Common.AppState,
    Core.Entities.Category,
    Core.Entities.User,
    Core.Interfaces.App,
    Core.Interfaces.Services,
    Core.Interfaces.Settings,
    Core.Interfaces.UI,
    System.Classes,
    System.JSON,
    System.SysUtils,
    System.Types,
    UI.AppStatusBar,
    Vcl.ComCtrls,
    Vcl.Controls,
    Winapi.Messages,
    Winapi.Windows
    ;

const
    // Спец-значение для ReloadUI: не сохранять/не восстанавливать выбранную категорию
    PRESERVE_CATEGORY_EMPTY_ID = -999;
    // Секция appstate.json с состоянием дерева, скоуп по файлу БД:
    // {"version":1,"databases":{"<путь БД>":{"expanded":[ключи узлов],"selected":"ключ выделенного узла"}}}
    TREE_STATE_SECTION = 'tree';
    // Seeded-пространство «Local User»: fallback FUserID при режиме
    // «Все пространства» для создающих операций и записи исполнителя запусков
    WORKSPACE_SEEDED_USER_ID = 1;

type
    // Логика дерева категорий: предикаты узлов, разрешение workspace,
    // CRUD категорий, инлайн-переименование, drag&drop.
    // Форма владеет TTreeView и DFM-обработчиками и делегирует сюда.
    TCategoryTreeController = class
    private
        FTree: TTreeView;
        FStatusBar: TAppStatusBar;
        FContext: IAppContext;
        FOnReloadUI: TProc<Integer>;
        FOnDataChanged: TProc;
        FAppState: TAppStateStore;
        FSuppressEvents: Boolean;
        FFilterUserID: Integer;
        FDefaultUserID: Integer;
        function GetDbScopeKey: string;
        function FindDbState(Databases: TJSONObject; const AScope: string): TJSONObject;
        function GetNodeStateKey(Node: TTreeNode): string;
        function LoadExpandedKeys: TStringList;
        procedure SaveExpandedKeys(AKeys: TStrings; const ASelectedKey: string);
        function LoadSelectedKey: string;
        function FindNodeByKey(const AKey: string): TTreeNode;
        procedure RestoreSelection;
        procedure CaptureExpandedKeys;
        procedure ApplyExpandedKeys;
    public
        constructor Create(ATree: TTreeView; AStatusBar: TAppStatusBar; AContext: IAppContext;
            const AOnReloadUI: TProc<Integer>; const AOnDataChanged: TProc;
            AAppState: TAppStateStore = nil);

        function IsVirtualCategory(Node: TTreeNode): Boolean;
        function IsWorkspaceNode(Node: TTreeNode): Boolean;
        function CanEditNode(Node: TTreeNode): Boolean;
        function IsDescendant(Parent, Node: TTreeNode): Boolean;
        function GetWorkspaceUserID(Node: TTreeNode): Integer;
        function GetSelectedCategoryUserID: Integer;
        // Выбрать узел обычной категории по ID (для перехода из настроек).
        // False = категория не найдена в текущем дереве (например, отфильтрована).
        function SelectCategoryByID(CategoryID: Integer): Boolean;

        procedure AddCategory;
        procedure DeleteCategory;
        procedure StartRename;
        procedure HandleEdited(Node: TTreeNode; var S: string);
        procedure HandleDragDrop(Source: TObject; X, Y: Integer);
        procedure HandleDragOver(Source: TObject; X, Y: Integer; var Accept: Boolean);
        procedure HandleMouseDown(Button: TMouseButton; X, Y: Integer);
        procedure HandleEndDrag;
        procedure HandleNodeExpanded(Node: TTreeNode);
        procedure HandleNodeCollapsed(Node: TTreeNode);
        procedure BeforeRebuild;
        procedure AfterRebuild;
        procedure SaveSelection;
        procedure CollapseAll;
        procedure ExpandAll;

        // Жесткий фильтр по пользователю (>0) перекрывает определение workspace
        property FilterUserID: Integer read FFilterUserID write FFilterUserID;
        // Пользователь по умолчанию, когда workspace определить не удалось
        property DefaultUserID: Integer read FDefaultUserID write FDefaultUserID;
    end;

implementation

uses
    ChainRunnerController,
    Common.Localization,
    Core.Entities.SavedQuery,
    System.Generics.Collections,
    System.Math
    ;

{ TCategoryTreeController }

constructor TCategoryTreeController.Create(ATree: TTreeView; AStatusBar: TAppStatusBar;
    AContext: IAppContext; const AOnReloadUI: TProc<Integer>; const AOnDataChanged: TProc;
    AAppState: TAppStateStore);
begin
    inherited Create;
    FTree := ATree;
    FStatusBar := AStatusBar;
    FContext := AContext;
    FOnReloadUI := AOnReloadUI;
    FOnDataChanged := AOnDataChanged;
    if AAppState <> nil then
        FAppState := AAppState
    else
        FAppState := AppState;
    FSuppressEvents := True;
    FFilterUserID := 0;
    FDefaultUserID := 0;
end;

function TCategoryTreeController.IsVirtualCategory(Node: TTreeNode): Boolean;
begin
    Result := Assigned(Node) and (Integer(IntPtr(Node.Data)) < 0);
end;

function TCategoryTreeController.IsWorkspaceNode(Node: TTreeNode): Boolean;
begin
    Result := Assigned(Node) and (Node.Data = nil) and not IsVirtualCategory(Node);
end;

function TCategoryTreeController.CanEditNode(Node: TTreeNode): Boolean;
var
    ChainID, SavedQueryID: Integer;
begin
    if (Node = nil) or IsWorkspaceNode(Node) then
        Exit(False);
    if IsVirtualCategory(Node) then
        Exit(TChainRunner.TryGetChainID(Integer(IntPtr(Node.Data)), ChainID) or
             TryGetSavedQueryID(Integer(IntPtr(Node.Data)), SavedQueryID));
    Result := True;
end;

function TCategoryTreeController.IsDescendant(Parent, Node: TTreeNode): Boolean;
begin
    Result := False;
    while Node <> nil do
    begin
        if Node = Parent then
            Exit(True);
        Node := Node.Parent;
    end;
end;

function TCategoryTreeController.GetWorkspaceUserID(Node: TTreeNode): Integer;
var
    RootNode: TTreeNode;
    User: TUserDTO;
    Cat: TCategoryDTO;
begin
    // 1. Если включен жесткий фильтр по пользователю
    if FFilterUserID > 0 then
        Exit(FFilterUserID);

    if Node = nil then
        Exit(FDefaultUserID); // Дефолт

    // 2. Если это конкретная категория, просто берем её UserID из БД
    if not IsVirtualCategory(Node) and (Node.Data <> nil) then
    begin
        Cat := FContext.CategoryService.GetCategoryByID(Integer(IntPtr(Node.Data)));
        if Cat.ID > 0 then
            Exit(Cat.UserID);
    end;

    // 3. Если это корень (Workspace), просто ищем его в списке пользователей
    RootNode := Node;
    while RootNode.Parent <> nil do
        RootNode := RootNode.Parent;

    if IsWorkspaceNode(RootNode) then
    begin
        for User in FContext.UserService.GetAllUsers do
            if SameText(User.Name, RootNode.Text) then
                Exit(User.ID);
    end;

    Result := FDefaultUserID;
end;

function TCategoryTreeController.GetSelectedCategoryUserID: Integer;
begin
    Result := GetWorkspaceUserID(FTree.Selected);
end;

function TCategoryTreeController.SelectCategoryByID(CategoryID: Integer): Boolean;
var
    Node: TTreeNode;
begin
    Result := False;
    if CategoryID <= 0 then
        Exit;

    Node := FTree.Items.GetFirstNode;
    while Node <> nil do
    begin
        // У виртуальных категорий Data отрицательный, у workspace - nil:
        // нас интересует только реальная категория с положительным ID.
        if (Node.Data <> nil) and (Integer(IntPtr(Node.Data)) = CategoryID) then
        begin
            Node.MakeVisible;
            Node.Selected := True;
            Exit(True);
        end;
        Node := Node.GetNext;
    end;
end;

procedure TCategoryTreeController.AddCategory;
var
    Node: TTreeNode;
    ParentID, TargetUserID, NewCatID: Integer;
    NewCatName: string;
    NewCat: TCategoryDTO;
begin
    Node := FTree.Selected;

    if Node = nil then
    begin
        FContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Category.SelectPrompt'));
        Exit;
    end;

    if IsVirtualCategory(Node) then
    begin
        FContext.MessagesHandler.ShowError(TUIStateLoader.GetMessage('Category.VirtualFolderError'));
        Exit;
    end;

    if IsWorkspaceNode(Node) then
        ParentID := 0
    else
        ParentID := Integer(IntPtr(Node.Data));

    TargetUserID := GetWorkspaceUserID(Node);
    NewCatName := TUIStateLoader.GetMessage('Category.NewDefaultName');
    if not FContext.MessagesHandler.AskInput(
        TUIStateLoader.GetMessage('Category.NewDefaultName'),
        TUIStateLoader.GetMessage('Category.NewNamePrompt'),
        NewCatName
    ) then Exit;

    NewCatName := Trim(NewCatName);
    if NewCatName = '' then
        Exit;

    try
        NewCat := Default(TCategoryDTO);
        NewCat.Name := NewCatName;
        NewCat.ParentID := ParentID;
        NewCat.UserID := TargetUserID;

        NewCatID := FContext.CategoryService.CreateCategory(NewCat);
        if Assigned(FOnReloadUI) then
            FOnReloadUI(NewCatID);

        Node := FTree.Selected;
        if (Node <> nil) and (Integer(IntPtr(Node.Data)) = NewCatID) then
            Node.EditText;

        FStatusBar.Flash(TUIStateLoader.GetMessage('Category.CreatedMsg', [NewCatName]));

        if Assigned(FOnDataChanged) then
            FOnDataChanged();
    except
        on E: Exception do
            FContext.MessagesHandler.ShowError(
                TUIStateLoader.GetMessage('Category.CreateError', [E.Message])
            );
    end;
end;

procedure TCategoryTreeController.DeleteCategory;
var
    Node: TTreeNode;
    Cat: TCategoryDTO;
begin
    Node := FTree.Selected;
    if (Node = nil) or IsVirtualCategory(Node) or IsWorkspaceNode(Node) then
        Exit;

    // Устаревший узел: категория уже удалена (дерево не перестроено)
    Cat := FContext.CategoryService.GetCategoryByID(Integer(IntPtr(Node.Data)));
    if Cat.ID = 0 then
        Exit;

    if FContext.MessagesHandler.AskConfirmation(
        TUIStateLoader.GetMessage('Category.DeleteWithChildrenConfirm', [Cat.Name]),
        TUIStateLoader.GetMessage('Common.Confirmation'),
        MB_YESNO or MB_ICONQUESTION
    ) then begin
        try
            FContext.CategoryService.DeleteCategory(Cat.ID);
            if Assigned(FOnReloadUI) then
                FOnReloadUI(PRESERVE_CATEGORY_EMPTY_ID);
            FStatusBar.Flash(TUIStateLoader.GetMessage('Category.DeleteMsg', [Cat.Name]));
            if Assigned(FOnDataChanged) then
                FOnDataChanged();
        except
            on E: Exception do
                FContext.MessagesHandler.ShowError(
                    TUIStateLoader.GetMessage('Category.DeleteError', [E.Message])
                );
        end;
    end;
end;

procedure TCategoryTreeController.StartRename;
var
    Node: TTreeNode;
begin
    Node := FTree.Selected;
    if Node = nil then
        Exit;

    if IsWorkspaceNode(Node) then
        FContext.MessagesHandler.ShowError(
            TUIStateLoader.GetMessage('Workspace.RenameError')
        )
    else if CanEditNode(Node) then
    begin
        Node.EditText;
    end;
end;

procedure TCategoryTreeController.HandleEdited(Node: TTreeNode; var S: string);
var
    Cat: TCategoryDTO;
    OldName: string;
    ChainID, SavedQueryID: Integer;
    Twin: TTreeNode;
    NodeValue: Integer;
begin
    NodeValue := Integer(IntPtr(Node.Data));

    if TryGetSavedQueryID(NodeValue, SavedQueryID) then
    begin
        OldName := Node.Text;
        S := Trim(S);
        if (S = '') or (S = OldName) then
        begin
            S := OldName;
            Exit;
        end;

        try
            FContext.SavedQueryService.RenameSavedQuery(SavedQueryID, S);
            for Twin in FTree.Items do
                if (Twin <> Node) and (Integer(IntPtr(Twin.Data)) = NodeValue) then
                    Twin.Text := S;
            if Assigned(FOnDataChanged) then
                FOnDataChanged();
        except
            on E: Exception do
            begin
                FContext.MessagesHandler.ShowError(
                    TUIStateLoader.GetMessage('SavedQueries.RenameError', [E.Message])
                );
                S := OldName;
            end;
        end;
        Exit;
    end;

    if TChainRunner.TryGetChainID(NodeValue, ChainID) then
    begin
        OldName := Node.Text;
        S := Trim(S);
        if (S = '') or (S = OldName) then
        begin
            S := OldName;
            Exit;
        end;

        try
            FContext.ChainService.RenameChain(ChainID, S);
            for Twin in FTree.Items do
                if (Twin <> Node) and (Integer(IntPtr(Twin.Data)) = NodeValue) then
                    Twin.Text := S;
            if Assigned(FOnDataChanged) then
                FOnDataChanged();
        except
            on E: Exception do
            begin
                FContext.MessagesHandler.ShowError(
                    TUIStateLoader.GetMessage('Chains.RenameError', [E.Message])
                );
                S := OldName;
            end;
        end;
        Exit;
    end;

    if IsVirtualCategory(Node) or IsWorkspaceNode(Node) then
    begin
        S := Node.Text;
        Exit;
    end;

    OldName := Node.Text;
    S := Trim(S);
    if (S = '') or (S = OldName) then
    begin
        S := OldName;
        Exit;
    end;

    try
        Cat := FContext.CategoryService.GetCategoryByID(Integer(IntPtr(Node.Data)));
        FContext.CategoryService.RenameCategory(Cat.ID, S);
        if Assigned(FOnDataChanged) then
            FOnDataChanged();
    except
        on E: Exception do
        begin
            FContext.MessagesHandler.ShowError(
                TUIStateLoader.GetMessage('Category.RenameError', [E.Message])
            );
            S := OldName;
        end;
    end;
end;

procedure TCategoryTreeController.HandleDragDrop(Source: TObject; X, Y: Integer);
var
    TargetNode, SourceNode: TTreeNode;
    NewParentID, SourceID, Position: Integer;
    HitTest: THitTests;
begin
    if (Source = FTree) and (FTree.Selected <> nil) then
    begin
        SourceNode := FTree.Selected;
        SourceID := Integer(IntPtr(SourceNode.Data));
        if SourceID < 0 then
            Exit;

        HitTest := FTree.GetHitTestInfoAt(X, Y);
        TargetNode := FTree.GetNodeAt(X, Y);
        if IsVirtualCategory(TargetNode) or IsWorkspaceNode(TargetNode) then
            Exit;

        if (htOnItem in HitTest) and (TargetNode <> nil) then
        begin
            NewParentID := Integer(IntPtr(TargetNode.Data));
            Position := -1;
        end
        else if TargetNode <> nil then
        begin
            if Y < TargetNode.DisplayRect(False).Top then
            begin
                if TargetNode.Parent <> nil then
                    NewParentID := Integer(IntPtr(TargetNode.Parent.Data))
                else
                    NewParentID := 0;
                Position := TargetNode.Index;
            end
            else
            begin
                if TargetNode.Parent <> nil then
                    NewParentID := Integer(IntPtr(TargetNode.Parent.Data))
                else
                    NewParentID := 0;
                Position := TargetNode.Index + 1;
            end;
        end
        else
        begin
            NewParentID := 0;
            Position := -1;
        end;

        if (NewParentID < 0) or (SourceID = NewParentID) or IsDescendant(SourceNode, TargetNode) then
            Exit;

        try
            FContext.CategoryService.MoveCategory(SourceID, NewParentID, Position);
            if Assigned(FOnReloadUI) then
                FOnReloadUI(SourceID);
        except
            on E: Exception do
                FContext.MessagesHandler.ShowError(
                    TUIStateLoader.GetMessage('Category.MoveError', [E.Message])
                );
        end;
    end;
end;

procedure TCategoryTreeController.HandleDragOver(Source: TObject; X, Y: Integer; var Accept: Boolean);
var
    TargetNode, SourceNode: TTreeNode;
begin
    Accept := False;
    TargetNode := FTree.GetNodeAt(X, Y);
    if (Source = FTree) and (FTree.Selected <> nil) then
    begin
        SourceNode := FTree.Selected;
        if IsVirtualCategory(TargetNode) or IsVirtualCategory(SourceNode) or IsWorkspaceNode(TargetNode) then
            Exit;
        if TargetNode <> nil then
            Accept := not IsDescendant(SourceNode, TargetNode)
        else
            Accept := True;
    end;
    FTree.Cursor := IfThen(IsVirtualCategory(TargetNode) or IsWorkspaceNode(TargetNode), crNo, crDefault);
end;

procedure TCategoryTreeController.HandleMouseDown(Button: TMouseButton; X, Y: Integer);
var
    Node: TTreeNode;
begin
    if Button = mbLeft then
    begin
        Node := FTree.GetNodeAt(X, Y);
        if IsVirtualCategory(Node) or IsWorkspaceNode(Node) then
            Exit;
        if (Node <> nil) and (Node.Selected) then
            FTree.BeginDrag(False, 5);
    end;
end;

procedure TCategoryTreeController.HandleEndDrag;
begin
    FTree.Cursor := crDefault;
end;

function TCategoryTreeController.GetNodeStateKey(Node: TTreeNode): string;
var
    User: TUserDTO;
begin
    if Node = nil then
        Exit('');

    if Node.Data = nil then
    begin
        if (FContext.DatabaseManager = nil) or (not FContext.DatabaseManager.IsConnected) then
            Exit('');
        for User in FContext.UserService.GetAllUsers do
            if SameText(User.Name, Node.Text) then
                Exit('u' + IntToStr(User.ID));
        Exit('');
    end;

    Result := IntToStr(Integer(IntPtr(Node.Data)));
end;

function TCategoryTreeController.GetDbScopeKey: string;
begin
    Result := '';
    if (FContext.DatabaseManager = nil) or (not FContext.DatabaseManager.IsConnected) then
        Exit;
    // DatabaseFile вместо парсинга строки подключения
    Result := LowerCase(Trim(FContext.DatabaseManager.DatabaseFile));
end;

function TCategoryTreeController.FindDbState(Databases: TJSONObject; const AScope: string): TJSONObject;
var
    I: Integer;
begin
    Result := nil;
    if Databases = nil then
        Exit;
    for I := 0 to Databases.Count - 1 do
        if CompareText(Databases.Pairs[I].JsonString.Value, AScope) = 0 then
        begin
            if Databases.Pairs[I].JsonValue is TJSONObject then
                Result := TJSONObject(Databases.Pairs[I].JsonValue);
            Exit;
        end;
end;

function TCategoryTreeController.LoadExpandedKeys: TStringList;
var
    Arr: TJSONArray;
    DbState: TJSONObject;
    Databases: TJSONObject;
    I: Integer;
    Scope: string;
    Section: TJSONValue;
begin
    Result := nil;
    Scope := GetDbScopeKey;
    if Scope = '' then
        Exit;

    Section := FAppState.ReadSection(TREE_STATE_SECTION);
    if Section = nil then
        Exit;

    try
        if not (Section is TJSONObject) then
            Exit;
        if not TJSONObject(Section).TryGetValue<TJSONObject>('databases', Databases) then
            Exit;
        DbState := FindDbState(Databases, Scope);
        if DbState = nil then
            Exit;
        if not DbState.TryGetValue<TJSONArray>('expanded', Arr) then
            Exit;

        Result := TStringList.Create;
        try
            Result.Sorted := True;
            Result.Duplicates := dupIgnore;
            for I := 0 to Arr.Count - 1 do
                if Arr.Items[I] is TJSONString then
                    Result.Add(TJSONString(Arr.Items[I]).Value);
        except
            FreeAndNil(Result);
            raise;
        end;
    finally
        Section.Free;
    end;
end;

procedure TCategoryTreeController.SaveExpandedKeys(AKeys: TStrings; const ASelectedKey: string);
var
    Arr: TJSONArray;
    Databases: TJSONObject;
    Entry: TJSONObject;
    I: Integer;
    OldPair: TJSONPair;
    Scope: string;
    Section: TJSONObject;
    SectionValue: TJSONValue;
begin
    Scope := GetDbScopeKey;
    if Scope = '' then
        Exit;

    SectionValue := FAppState.ReadSection(TREE_STATE_SECTION);
    if SectionValue is TJSONObject then
        Section := TJSONObject(SectionValue)
    else
    begin
        SectionValue.Free;
        Section := TJSONObject.Create;
    end;

    if not Section.TryGetValue<TJSONObject>('databases', Databases) then
    begin
        Databases := TJSONObject.Create;
        Section.RemovePair('databases').Free;
        Section.AddPair('databases', Databases);
    end;

    Arr := TJSONArray.Create;
    for I := 0 to AKeys.Count - 1 do
        Arr.AddElement(TJSONString.Create(AKeys[I]));
    Entry := TJSONObject.Create;
    Entry.AddPair('expanded', Arr);
    if ASelectedKey <> '' then
        Entry.AddPair('selected', ASelectedKey);

    OldPair := Databases.RemovePair(Scope);
    OldPair.Free;
    Databases.AddPair(Scope, Entry);

    Section.RemovePair('expanded').Free;
    Section.RemovePair('version').Free;
    Section.AddPair('version', TJSONNumber.Create(1));

    FAppState.WriteSection(TREE_STATE_SECTION, Section);
end;

procedure TCategoryTreeController.CaptureExpandedKeys;
var
    Key: string;
    Keys: TStringList;
    Node: TTreeNode;
begin
    if FTree = nil then
        Exit;

    Keys := TStringList.Create;
    try
        Keys.Sorted := True;
        Keys.Duplicates := dupIgnore;
        Node := FTree.Items.GetFirstNode;
        while Node <> nil do
        begin
            if Node.Expanded then
            begin
                Key := GetNodeStateKey(Node);
                if Key <> '' then
                    Keys.Add(Key);
            end;
            Node := Node.GetNext;
        end;
        SaveExpandedKeys(Keys, GetNodeStateKey(FTree.Selected));
    finally
        Keys.Free;
    end;
end;

procedure TCategoryTreeController.ApplyExpandedKeys;
var
    FoundKeys: TStringList;
    Key: string;
    Keys: TStringList;
    Node: TTreeNode;
begin
    if FTree = nil then
        Exit;

    Keys := LoadExpandedKeys;
    if Keys = nil then
        Exit;

    FoundKeys := TStringList.Create;
    try
        FoundKeys.Sorted := True;
        FoundKeys.Duplicates := dupIgnore;
        FTree.Items.BeginUpdate;
        try
            Node := FTree.Items.GetFirstNode;
            while Node <> nil do
            begin
                Key := GetNodeStateKey(Node);
                if (Key <> '') and (Keys.IndexOf(Key) >= 0) then
                begin
                    Node.Expand(False);
                    FoundKeys.Add(Key);
                end;
                Node := Node.GetNext;
            end;
        finally
            FTree.Items.EndUpdate;
        end;
        if (FoundKeys.Count > 0) and (FoundKeys.Count < Keys.Count) then
            SaveExpandedKeys(FoundKeys, GetNodeStateKey(FTree.Selected));
    finally
        FoundKeys.Free;
        Keys.Free;
    end;
end;

function TCategoryTreeController.LoadSelectedKey: string;
var
    DbState, Databases: TJSONObject;
    Scope: string;
    Section: TJSONValue;
begin
    Result := '';
    Scope := GetDbScopeKey;
    if Scope = '' then
        Exit;

    Section := FAppState.ReadSection(TREE_STATE_SECTION);
    if Section = nil then
        Exit;

    try
        if not (Section is TJSONObject) then
            Exit;
        if not TJSONObject(Section).TryGetValue<TJSONObject>('databases', Databases) then
            Exit;
        DbState := FindDbState(Databases, Scope);
        if DbState = nil then
            Exit;
        DbState.TryGetValue<string>('selected', Result);
    finally
        Section.Free;
    end;
end;

function TCategoryTreeController.FindNodeByKey(const AKey: string): TTreeNode;
var
    Node: TTreeNode;
begin
    Result := nil;
    if (FTree = nil) or (AKey = '') then
        Exit;
    Node := FTree.Items.GetFirstNode;
    while Node <> nil do
    begin
        if GetNodeStateKey(Node) = AKey then
            Exit(Node);
        Node := Node.GetNext;
    end;
end;

procedure TCategoryTreeController.RestoreSelection;
var
    Key: string;
    Node: TTreeNode;
begin
    if FTree = nil then
        Exit;
    if FTree.Selected <> nil then
        Exit;
    Key := LoadSelectedKey;
    if Key = '' then
        Exit;
    Node := FindNodeByKey(Key);
    if Node = nil then
        Exit;
    Node.Selected := True;
    Node.MakeVisible;
end;

procedure TCategoryTreeController.HandleNodeExpanded(Node: TTreeNode);
begin
    if FSuppressEvents then
        Exit;
    CaptureExpandedKeys;
end;

procedure TCategoryTreeController.HandleNodeCollapsed(Node: TTreeNode);
begin
    if FSuppressEvents then
        Exit;
    CaptureExpandedKeys;
end;

procedure TCategoryTreeController.BeforeRebuild;
begin
    FSuppressEvents := True;
end;

procedure TCategoryTreeController.AfterRebuild;
begin
    try
        ApplyExpandedKeys;
        RestoreSelection;
        SaveSelection;
    finally
        FSuppressEvents := False;
    end;
end;

procedure TCategoryTreeController.SaveSelection;
var
    Keys: TStringList;
begin
    if (FTree = nil) or (FTree.Items.Count = 0) then
        Exit;
    Keys := LoadExpandedKeys;
    try
        if Keys = nil then
            Keys := TStringList.Create;
        SaveExpandedKeys(Keys, GetNodeStateKey(FTree.Selected));
    finally
        Keys.Free;
    end;
end;

procedure TCategoryTreeController.CollapseAll;
var
    Keys: TStringList;
begin
    if FTree = nil then
        Exit;

    FSuppressEvents := True;
    try
        FTree.FullCollapse;
        Keys := TStringList.Create;
        try
            SaveExpandedKeys(Keys, GetNodeStateKey(FTree.Selected));
        finally
            Keys.Free;
        end;
    finally
        FSuppressEvents := False;
    end;
end;

procedure TCategoryTreeController.ExpandAll;
begin
    if FTree = nil then
        Exit;

    FSuppressEvents := True;
    try
        FTree.FullExpand;
        CaptureExpandedKeys;
    finally
        FSuppressEvents := False;
    end;
end;

end.
