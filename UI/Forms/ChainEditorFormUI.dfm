object ChainEditorForm: TChainEditorForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'ChainEditorForm'
  ClientHeight = 613
  ClientWidth = 700
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  KeyPreview = True
  Position = poMainFormCenter
  OnDestroy = FormDestroy
  OnKeyDown = FormKeyDown
  TextHeight = 15
  object lblName: TLabel
    Left = 12
    Top = 15
    Width = 35
    Height = 15
    Caption = 'Name:'
  end
  object lblSteps: TLabel
    Left = 12
    Top = 47
    Width = 61
    Height = 15
    Caption = 'Chain steps'
  end
  object lblPause: TLabel
    Left = 12
    Top = 350
    Width = 109
    Height = 15
    Caption = 'Pause after step, sec:'
  end
  object lblPauseHint: TLabel
    Left = 12
    Top = 378
    Width = 320
    Height = 30
    AutoSize = False
    Caption = 'Delay after the selected step before the next one'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clGray
    Font.Height = -11
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    WordWrap = True
  end
  object lblTimeout: TLabel
    Left = 152
    Top = 350
    Width = 88
    Height = 15
    Caption = 'Step timeout, sec:'
  end
  object lblTimeoutHint: TLabel
    Left = 152
    Top = 378
    Width = 180
    Height = 30
    AutoSize = False
    Caption = 'Maximum typing time; 0 - default limit of 20 sec'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clGray
    Font.Height = -11
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    WordWrap = True
  end
  object lblTarget: TLabel
    Left = 12
    Top = 421
    Width = 104
    Height = 15
    Caption = 'Step target window:'
  end
  object lblTargetHint: TLabel
    Left = 152
    Top = 421
    Width = 200
    Height = 15
    AutoSize = False
    Caption = 'Title substring or window class; empty - chain window'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clGray
    Font.Height = -11
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    WordWrap = True
  end
  object lblVars: TLabel
    Left = 12
    Top = 475
    Width = 141
    Height = 15
    Caption = 'Step variables (NAME=value):'
  end
  object lblVarsHint: TLabel
    Left = 152
    Top = 475
    Width = 220
    Height = 15
    AutoSize = False
    Caption = 'One assignment per line; used as {CVAR:NAME}'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clGray
    Font.Height = -11
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
    WordWrap = True
  end
  object lblLibrary: TLabel
    Left = 352
    Top = 47
    Width = 76
    Height = 15
    Caption = 'Snippet library'
  end
  object lblLibraryHint: TLabel
    Left = 352
    Top = 380
    Width = 336
    Height = 15
    AutoSize = False
    Caption = 'Or double-click a snippet'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clGray
    Font.Height = -11
    Font.Name = 'Segoe UI'
    Font.Style = []
    ParentFont = False
  end
  object edName: TEdit
    Left = 90
    Top = 12
    Width = 598
    Height = 23
    TabOrder = 0
  end
  object lvSteps: TListView
    Left = 12
    Top = 67
    Width = 320
    Height = 272
    Columns = <
      item
        Caption = 'No'
        Width = 40
      end
      item
        Caption = 'Snippet'
        Width = 190
      end
      item
        Caption = 'Pause, sec'
        Width = 50
      end
      item
        Caption = 'Options'
        Width = 40
      end>
    DragMode = dmAutomatic
    GridLines = False
    HideSelection = False
    ReadOnly = True
    RowSelect = True
    TabOrder = 1
    ViewStyle = vsReport
    OnDragDrop = lvStepsDragDrop
    OnDragOver = lvStepsDragOver
    OnSelectItem = lvStepsSelectItem
  end
  object edPause: TEdit
    Left = 90
    Top = 347
    Width = 55
    Height = 23
    MaxLength = 5
    NumbersOnly = True
    TabOrder = 2
    OnExit = edPauseExit
  end
  object edTimeout: TEdit
    Left = 260
    Top = 347
    Width = 55
    Height = 23
    MaxLength = 5
    NumbersOnly = True
    TabOrder = 3
    OnExit = edTimeoutExit
  end
  object edTarget: TEdit
    Left = 152
    Top = 440
    Width = 180
    Height = 23
    MaxLength = 200
    TabOrder = 4
    OnExit = edTargetExit
  end
  object memVars: TMemo
    Left = 12
    Top = 494
    Width = 320
    Height = 70
    ScrollBars = ssVertical
    TabOrder = 5
    OnExit = memVarsExit
  end
  object btnMoveUp: TButton
    Left = 12
    Top = 574
    Width = 64
    Height = 25
    Caption = 'Up'
    TabOrder = 6
    OnClick = btnMoveUpClick
  end
  object btnMoveDown: TButton
    Left = 82
    Top = 574
    Width = 64
    Height = 25
    Caption = 'Down'
    TabOrder = 7
    OnClick = btnMoveDownClick
  end
  object btnRemoveStep: TButton
    Left = 228
    Top = 574
    Width = 104
    Height = 25
    Caption = 'Remove step'
    TabOrder = 8
    OnClick = btnRemoveStepClick
  end
  object edSearch: TEdit
    Left = 352
    Top = 67
    Width = 336
    Height = 23
    TabOrder = 9
    TextHint = 'Search...'
    OnChange = edSearchChange
  end
  object lvLibrary: TListView
    Left = 352
    Top = 94
    Width = 336
    Height = 245
    Columns = <
      item
        Caption = 'Snippet'
        Width = 210
      end
      item
        Caption = 'Workspace'
        Width = 118
      end>
    GridLines = False
    HideSelection = False
    ReadOnly = True
    RowSelect = True
    TabOrder = 10
    ViewStyle = vsReport
    OnDblClick = lvLibraryDblClick
    OnSelectItem = lvLibrarySelectItem
  end
  object btnAddStep: TButton
    Left = 352
    Top = 345
    Width = 140
    Height = 25
    Caption = 'Add step'
    Enabled = False
    TabOrder = 11
    OnClick = btnAddStepClick
  end
  object chkAutoEnter: TCheckBox
    Left = 352
    Top = 402
    Width = 336
    Height = 17
    Caption = 'Auto Enter after step'
    TabOrder = 12
  end
  object chkContinueOnError: TCheckBox
    Left = 352
    Top = 440
    Width = 336
    Height = 17
    Caption = 'Continue the chain after a step error'
    TabOrder = 13
  end
  object btnOK: TButton
    Left = 492
    Top = 574
    Width = 94
    Height = 25
    Caption = 'OK'
    Default = True
    TabOrder = 14
    OnClick = btnOKClick
  end
  object btnCancel: TButton
    Left = 594
    Top = 574
    Width = 94
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 15
  end
end
