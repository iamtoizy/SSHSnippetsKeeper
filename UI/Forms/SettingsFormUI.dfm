object SettingsForm: TSettingsForm
  Left = 0
  Top = 0
  BorderStyle = bsDialog
  Caption = #1053#1072#1089#1090#1088#1086#1081#1082#1080
  ClientHeight = 441
  ClientWidth = 800
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poScreenCenter
  OnCloseQuery = FormCloseQuery
  OnShow = FormShow
  TextHeight = 15
  object lvNav: TListView
    Left = 0
    Top = 0
    Width = 170
    Height = 408
    HideSelection = False
    ReadOnly = True
    RowSelect = True
    TabOrder = 0
    ViewStyle = vsList
    OnChange = lvNavChange
  end
  object pcSettings: TPageControl
    Left = 170
    Top = 0
    Width = 630
    Height = 408
    ActivePage = tsLocalSync
    TabOrder = 1
    object tsHotkeys: TTabSheet
      TabVisible = False
      Caption = #1043#1086#1088#1103#1095#1080#1077' '#1082#1083#1072#1074#1080#1096#1080
      object gbGlobalHotkeys: TGroupBox
        Left = 0
        Top = 0
        Width = 616
        Height = 139
        Align = alTop
        Caption = #1043#1083#1086#1073#1072#1083#1100#1085#1099#1077
        TabOrder = 0
        object hkQuickSearch: THotKey
          Left = 420
          Top = 18
          Width = 193
          Height = 23
          HotKey = 32833
          TabOrder = 0
        end
        object hkPassGen: THotKey
          Left = 420
          Top = 47
          Width = 193
          Height = 23
          HotKey = 32833
          TabOrder = 1
        end
        object hkRepeatLast: THotKey
          Left = 420
          Top = 76
          Width = 193
          Height = 23
          HotKey = 32849
          TabOrder = 2
        end
        object hkFavSlots: THotKey
          Left = 420
          Top = 105
          Width = 193
          Height = 23
          HotKey = 32818
          TabOrder = 3
        end
        object chkEnableQuickSearch: TCheckBox
          Left = 16
          Top = 21
          Width = 398
          Height = 17
          Caption = #1043#1083#1086#1073#1072#1083#1100#1085#1099#1081' '#1074#1099#1079#1086#1074' "'#1055#1072#1085#1077#1083#1080' '#1073#1099#1089#1090#1088#1086#1075#1086' '#1087#1086#1080#1089#1082#1072'"'
          TabOrder = 4
        end
        object chkEnablePassGen: TCheckBox
          Left = 16
          Top = 50
          Width = 398
          Height = 17
          Caption = #1043#1083#1086#1073#1072#1083#1100#1085#1099#1081' '#1074#1099#1079#1086#1074' "'#1043#1077#1085#1077#1088#1072#1090#1086#1088#1072' '#1087#1072#1088#1086#1083#1077#1081'"'
          TabOrder = 5
        end
        object chkEnableRepeatLast: TCheckBox
          Left = 16
          Top = 79
          Width = 398
          Height = 17
          Caption = #1055#1086#1074#1090#1086#1088' '#1087#1086#1089#1083#1077#1076#1085#1077#1075#1086' '#1089#1085#1080#1087#1087#1077#1090#1072' ('#1080#1089#1087#1086#1083#1100#1079#1091#1077#1090#1089#1103' '#1087#1086#1089#1083#1077#1076#1085#1080#1081' '#1079#1072#1087#1091#1089#1082')'
          TabOrder = 6
        end
        object chkEnableFavSlots: TCheckBox
          Left = 16
          Top = 108
          Width = 398
          Height = 17
          Caption = #1057#1083#1086#1090#1099' '#1080#1079#1073#1088#1072#1085#1085#1086#1075#1086' 1..0 ('#1094#1080#1092#1088#1072' '#1087#1086#1076#1089#1090#1072#1074#1083#1103#1077#1090#1089#1103' '#1072#1074#1090#1086#1084#1072#1090#1080#1095#1077#1089#1082#1080', '#1074#1072#1078#1085#1099' '#1090#1086#1083#1100#1082#1086' '#1084#1086#1076#1080#1092#1080#1082#1072#1090#1086#1088#1099')'
          TabOrder = 7
        end
      end
      object gbAppHotkeys: TGroupBox
        Left = 0
        Top = 139
        Width = 616
        Height = 297
        Align = alClient
        Caption = #1051#1086#1082#1072#1083#1100#1085#1099#1077
        TabOrder = 1
        object lvHotkeys: TListView
          Left = 2
          Top = 40
          Width = 612
          Height = 168
          Align = alClient
          Columns = <
            item
              Caption = #1050#1072#1090#1077#1075#1086#1088#1080#1103
              Width = 100
            end
            item
              Caption = #1044#1077#1081#1089#1090#1074#1080#1077
              Tag = 1
              Width = 100
            end
            item
              Caption = #1050#1083#1072#1074#1080#1096#1080
              Tag = 2
              Width = 100
            end>
          HideSelection = False
          ReadOnly = True
          RowSelect = True
          TabOrder = 0
          ViewStyle = vsReport
          OnCompare = lvHotkeysCompare
          OnDeletion = lvHotkeysDeletion
          OnSelectItem = lvHotkeysSelectItem
        end
        object pEditor: TPanel
          Left = 2
          Top = 208
          Width = 612
          Height = 87
          Align = alBottom
          BevelOuter = bvNone
          TabOrder = 1
          object lbHotkey: TLabel
            Left = 5
            Top = 10
            Width = 100
            Height = 15
            Caption = #1043#1086#1088#1103#1095#1072#1103' '#1082#1083#1072#1074#1080#1096#1072':'
          end
          object lbAction: TLabel
            Left = 5
            Top = 36
            Width = 54
            Height = 15
            Caption = #1044#1077#1081#1089#1090#1074#1080#1077':'
          end
          object lbActionID: TLabel
            Left = 5
            Top = 63
            Width = 90
            Height = 15
            Caption = #1048#1076#1077#1085#1090#1080#1092#1080#1082#1072#1090#1086#1088':'
          end
          object hkEditor: THotKey
            Left = 171
            Top = 6
            Width = 380
            Height = 23
            HotKey = 32833
            TabOrder = 0
          end
          object bApplyShortcut: TButton
            Left = 557
            Top = 6
            Width = 23
            Height = 23
            Caption = #55357#56510
            TabOrder = 1
            OnClick = bApplyShortcutClick
          end
          object bResetShortcut: TButton
            Left = 586
            Top = 6
            Width = 23
            Height = 23
            Caption = #8634
            TabOrder = 2
            OnClick = bResetShortcutClick
          end
          object ebAction: TEdit
            Left = 171
            Top = 33
            Width = 438
            Height = 23
            ReadOnly = True
            TabOrder = 3
          end
          object ebActionID: TEdit
            Left = 171
            Top = 60
            Width = 438
            Height = 23
            ReadOnly = True
            TabOrder = 4
          end
        end
        object ebSearchHotkeys: TEdit
          Left = 2
          Top = 17
          Width = 612
          Height = 23
          Align = alTop
          TabOrder = 2
          OnChange = ebSearchHotkeysChange
        end
      end
    end
    object tsLocalSync: TTabSheet
      TabVisible = False
      Caption = 'Markdown-'#1089#1080#1085#1093#1088#1086#1085#1080#1079#1072#1094#1080#1103
      ImageIndex = 1
      object ledMarkdownPath: TLabeledEdit
        Left = 3
        Top = 24
        Width = 574
        Height = 23
        EditLabel.Width = 101
        EditLabel.Height = 15
        EditLabel.Caption = #1055#1091#1090#1100' '#1082' '#1093#1088#1072#1085#1080#1083#1080#1097#1091
        TabOrder = 0
        Text = ''
      end
      object bSelectVaultPath: TButton
        Left = 584
        Top = 24
        Width = 23
        Height = 23
        Caption = #55357#56514
        TabOrder = 1
        OnClick = bSelectVaultPathClick
      end
      object cbSyncOnStart: TCheckBox
        Left = 3
        Top = 53
        Width = 575
        Height = 17
        Caption = #1057#1080#1085#1093#1088#1086#1085#1080#1079#1072#1094#1080#1103' '#1087#1088#1080' '#1079#1072#1087#1091#1089#1082#1077' '#1087#1088#1080#1083#1086#1078#1077#1085#1080#1103
        TabOrder = 2
      end
      object cbSyncOnExit: TCheckBox
        Left = 3
        Top = 76
        Width = 574
        Height = 17
        Caption = #1057#1080#1085#1093#1088#1086#1085#1080#1079#1072#1094#1080#1103' '#1087#1088#1080' '#1079#1072#1082#1088#1099#1090#1080#1080' '#1087#1088#1080#1083#1086#1078#1077#1085#1080#1103
        TabOrder = 3
      end
      object cbAutoExport: TCheckBox
        Left = 3
        Top = 99
        Width = 574
        Height = 17
        Caption = #1055#1077#1088#1080#1086#1076#1080#1095#1077#1089#1082#1072#1103' '#1089#1080#1085#1093#1088#1086#1085#1080#1079#1072#1094#1080#1103' '#1089' Markdown-'#1093#1088#1072#1085#1080#1083#1080#1097#1077#1084
        TabOrder = 4
      end
      object lbAutoExportInterval: TLabel
        Left = 3
        Top = 126
        Width = 63
        Height = 15
        Caption = #1048#1085#1090#1077#1088#1074#1072#1083#58
      end
      object cbAutoExportInterval: TComboBox
        Left = 120
        Top = 122
        Width = 180
        Height = 23
        Style = csDropDownList
        ItemIndex = 2
        TabOrder = 5
        Items.Strings = (
          '1 minute'
          '2 minutes'
          '5 minutes'
          '10 minutes'
          '15 minutes'
          '30 minutes')
      end
    end
    object tsLocal: TTabSheet
      TabVisible = False
      Caption = 'tsLocal'
      object gbLocal: TGroupBox
        Left = 3
        Top = 3
        Width = 610
        Height = 150
        Caption = 'gbLocal'
        TabOrder = 0
        object lbLocalTimeout: TLabel
          Left = 12
          Top = 24
          Width = 120
          Height = 15
          Caption = 'lbLocalTimeout'
        end
        object cbLocalTimeout: TComboBox
          Left = 140
          Top = 21
          Width = 200
          Height = 23
          Style = csDropDownList
          ItemIndex = 3
          TabOrder = 0
          Items.Strings = (
            '1 s'
            '5 s'
            '10 s'
            '30 s'
            '1 min'
            '2 min'
            '5 min'
            '10 min')
        end
        object lbLocalMaxOutput: TLabel
          Left = 12
          Top = 58
          Width = 120
          Height = 15
          Caption = 'lbLocalMaxOutput'
        end
        object cbLocalMaxOutput: TComboBox
          Left = 140
          Top = 55
          Width = 200
          Height = 23
          Style = csDropDownList
          ItemIndex = 0
          TabOrder = 1
          Items.Strings = (
            '64 KiB'
            '128 KiB'
            '256 KiB'
            '512 KiB'
            '1 MiB'
            '2 MiB'
            '5 MiB'
            '10 MiB')
        end
        object lbLocalMode: TLabel
          Left = 12
          Top = 92
          Width = 120
          Height = 15
          Caption = 'lbLocalMode'
        end
        object cbLocalMode: TComboBox
          Left = 140
          Top = 89
          Width = 200
          Height = 23
          Style = csDropDownList
          ItemIndex = 0
          TabOrder = 2
          Items.Strings = (
            'stdout'
            'stderr'
            'json')
        end
      end
    end
    object tsApplications: TTabSheet
      TabVisible = False
      Caption = #1055#1088#1080#1083#1086#1078#1077#1085#1080#1103
      object lvApplications: TListView
        Left = 0
        Top = 0
        Width = 616
        Height = 326
        Align = alClient
        Checkboxes = True
        Columns = <
          item
            Caption = #1055#1088#1086#1094#1077#1089#1089
            Width = 300
          end>
        HideSelection = False
        ReadOnly = True
        RowSelect = True
        TabOrder = 0
        ViewStyle = vsReport
        OnSelectItem = lvApplicationsSelectItem
        OnDblClick = lvApplicationsDblClick
      end
      object pApplicationsButtons: TPanel
        Left = 0
        Top = 326
        Width = 616
        Height = 64
        Align = alBottom
        BevelOuter = bvNone
        TabOrder = 1
        object bAppAdd: TButton
          Left = 3
          Top = 5
          Width = 100
          Height = 25
          Caption = #1044#1086#1073#1072#1074#1080#1090#1100
          TabOrder = 0
          OnClick = bAppAddClick
        end
        object bAppRename: TButton
          Left = 109
          Top = 5
          Width = 100
          Height = 25
          Caption = #1055#1077#1088#1077#1080#1084#1077#1085#1086#1074#1072#1090#1100
          TabOrder = 1
          OnClick = bAppRenameClick
        end
        object bAppDelete: TButton
          Left = 215
          Top = 5
          Width = 100
          Height = 25
          Caption = #1059#1076#1072#1083#1080#1090#1100
          TabOrder = 2
          OnClick = bAppDeleteClick
        end
        object bAppPick: TButton
          Left = 321
          Top = 5
          Width = 100
          Height = 25
          Caption = #1048#1079' '#1089#1087#1080#1089#1082#1072'...'
          TabOrder = 3
          OnClick = bAppPickClick
        end
        object bAppProfile: TButton
          Left = 427
          Top = 5
          Width = 100
          Height = 25
          Caption = #1055#1088#1086#1092#1080#1083#1100'...'
          TabOrder = 4
          OnClick = bAppProfileClick
        end
        object bAppDenyRules: TButton
          Left = 3
          Top = 36
          Width = 220
          Height = 25
          Caption = 'DenyRules'
          TabOrder = 5
          OnClick = bAppDenyRulesClick
        end
        object bAppDiag: TButton
          Left = 229
          Top = 36
          Width = 220
          Height = 25
          Caption = #1044#1080#1072#1075#1085#1086#1089#1090#1080#1082#1072'...'
          TabOrder = 6
          OnClick = bAppDiagClick
        end
        object bAppTitleSets: TButton
          Left = 455
          Top = 36
          Width = 157
          Height = 25
          Caption = #1053#1072#1073#1086#1088#1099' '#1079#1072#1075#1086#1083#1086#1074#1082#1086#1074'...'
          TabOrder = 7
          OnClick = bAppTitleSetsClick
        end
      end
    end
    object tsGeneral: TTabSheet
      TabVisible = False
      Caption = #1054#1073#1097#1080#1077
      object cbTagsMatchAll: TCheckBox
        Left = 3
        Top = 3
        Width = 610
        Height = 17
        Caption = #1055#1086#1082#1072#1079#1099#1074#1072#1090#1100#32#1090#1086#1083#1100#1082#1086#32#1089#1085#1080#1087#1087#1077#1090#1099#44#32#1089#1086#1076#1077#1088#1078#1072#1097#1080#1077#32#1074#1089#1077#32#1074#1099#1073#1088#1072#1085#1085#1099#1077#32#1090#1077#1075#1080
        TabOrder = 0
      end
      object lbVCLStyle: TLabel
        Left = 3
        Top = 32
        Width = 98
        Height = 13
        Caption = #1057#1090#1080#1083#1100' '#1080#1085#1090#1077#1088#1092#1077#1081#1089#1072':'
      end
      object cbVCLStyle: TComboBox
        Left = 3
        Top = 48
        Width = 220
        Height = 21
        Style = csDropDownList
        ItemIndex = 0
        Items.Strings = (
          'Windows')
        TabOrder = 1
        OnChange = cbVCLStyleChange
      end
      object lbDbLauncherMode: TLabel
        Left = 240
        Top = 32
        Width = 180
        Height = 13
        Caption = 'lbDbLauncherMode'
      end
      object cbDbLauncherMode: TComboBox
        Left = 240
        Top = 48
        Width = 220
        Height = 21
        Style = csDropDownList
        ItemIndex = 0
        Items.Strings = (
          'cbDbLauncherMode0'
          'cbDbLauncherMode1'
          'cbDbLauncherMode2')
        TabOrder = 2
      end
      object bDbLauncherHelp: TButton
        Left = 464
        Top = 47
        Width = 86
        Height = 23
        Caption = 'bDbLauncherHelp'
        TabOrder = 3
        OnClick = bDbLauncherHelpClick
      end
      object gbSnippetColumns: TGroupBox
        Left = 3
        Top = 88
        Width = 610
        Height = 98
        Caption = #1050#1086#1083#1086#1085#1082#1080' '#1089#1087#1080#1089#1082#1072' '#1089#1085#1080#1087#1087#1077#1090#1086#1074
        TabOrder = 2
        object cbColLanguage: TCheckBox
          Left = 12
          Top = 22
          Width = 590
          Height = 17
          Caption = #1071#1079#1099#1082
          TabOrder = 0
        end
        object cbColLastRun: TCheckBox
          Left = 12
          Top = 45
          Width = 590
          Height = 17
          Caption = #1055#1086#1089#1083#1077#1076#1085#1080#1081' '#1079#1072#1087#1091#1089#1082
          TabOrder = 1
        end
        object cbColUpdated: TCheckBox
          Left = 12
          Top = 68
          Width = 590
          Height = 17
          Caption = #1055#1086#1089#1083#1077#1076#1085#1077#1077' '#1080#1079#1084#1077#1085#1077#1085#1080#1077
          TabOrder = 2
        end
      end
      object gbBackup: TGroupBox
        Left = 3
        Top = 194
        Width = 610
        Height = 148
        Caption = #1056#1077#1079#1077#1088#1074#1085#1086#1077#32#1082#1086#1087#1080#1088#1086#1074#1072#1085#1080#1077#32#1073#1072#1079#1099#32#1076#1072#1085#1085#1099#1093
        TabOrder = 3
        object lbBackupInterval: TLabel
          Left = 12
          Top = 53
          Width = 50
          Height = 15
          Caption = #1048#1085#1090#1077#1088#1074#1072#1083#58
        end
        object lbBackupKeep: TLabel
          Left = 330
          Top = 53
          Width = 90
          Height = 15
          Caption = #1061#1088#1072#1085#1080#1090#1100#32#1082#1086#1087#1080#1081#58
        end
        object lbBackupLast: TLabel
          Left = 205
          Top = 90
          Width = 380
          Height = 15
          Caption = #1055#1086#1089#1083#1077#1076#1085#1103#1103#32#1082#1086#1087#1080#1103#58#32#1077#1097#1105#32#1085#1077#32#1089#1086#1079#1076#1072#1074#1072#1083#1072#1089#1100
        end
        object chkBackupEnabled: TCheckBox
          Left = 12
          Top = 22
          Width = 590
          Height = 17
          Caption = #1040#1074#1090#1086#1084#1072#1090#1080#1095#1077#1089#1082#1080#32#1089#1086#1079#1076#1072#1074#1072#1090#1100#32#1088#1077#1079#1077#1088#1074#1085#1099#1077#32#1082#1086#1087#1080#1080
          TabOrder = 0
        end
        object cbBackupInterval: TComboBox
          Left = 120
          Top = 49
          Width = 180
          Height = 23
          Style = csDropDownList
          ItemIndex = 3
          TabOrder = 1
          Items.Strings = (
            '1 hour'
            '6 hours'
            '12 hours'
            '24 hours'
            '3 days'
            '7 days')
        end
        object seBackupKeep: TSpinEdit
          Left = 440
          Top = 49
          Width = 70
          Height = 23
          MaxValue = 20
          MinValue = 1
          TabOrder = 2
          Value = 3
        end
        object bBackupCreateNow: TButton
          Left = 12
          Top = 85
          Width = 180
          Height = 25
          Caption = #1057#1086#1079#1076#1072#1090#1100#32#1082#1086#1087#1080#1102#32#1089#1077#1081#1095#1072#1089
          TabOrder = 3
          OnClick = bBackupCreateNowClick
        end
      end
      object bCompletionManager: TButton
        Left = 3
        Top = 350
        Width = 240
        Height = 25
        Caption = #1052#1077#1085#1077#1076#1078#1077#1088' '#1072#1074#1090#1086#1076#1086#1087#1086#1083#1085#1077#1085#1080#1103'...'
        TabOrder = 4
        OnClick = bCompletionManagerClick
      end
    end
    object tsSecurity: TTabSheet
      TabVisible = False
      Caption = #1041#1077#1079#1086#1087#1072#1089#1085#1086#1089#1090#1100
      object gbSecurityScan: TGroupBox
        Left = 3
        Top = 3
        Width = 610
        Height = 148
        Caption = #1055#1088#1086#1074#1077#1088#1082#1072' '#1089#1077#1082#1088#1077#1090#1086#1074
        TabOrder = 0
        object cbSecurityStrict: TCheckBox
          Left = 12
          Top = 22
          Width = 590
          Height = 17
          Caption = #1057#1090#1088#1086#1075#1072#1103' '#1087#1088#1086#1074#1077#1088#1082#1072' '#1089#1077#1082#1088#1077#1090#1086#1074' '#1087#1088#1080' '#1079#1072#1087#1091#1089#1082#1077' '#1080' '#1089#1086#1093#1088#1072#1085#1077#1085#1080#1080
          TabOrder = 0
        end
        object cbSecurityBackground: TCheckBox
          Left = 12
          Top = 45
          Width = 590
          Height = 17
          Caption = #1055#1077#1088#1080#1086#1076#1080#1095#1077#1089#1082#1072#1103' '#1087#1088#1086#1074#1077#1088#1082#1072' '#1074#1089#1077#1093' '#1089#1085#1080#1087#1087#1077#1090#1086#1074' '#1074' '#1092#1086#1085#1077
          TabOrder = 1
        end
        object lbSecurityInterval: TLabel
          Left = 12
          Top = 73
          Width = 63
          Height = 15
          Caption = #1048#1085#1090#1077#1088#1074#1072#1083#58
        end
        object cbSecurityInterval: TComboBox
          Left = 120
          Top = 69
          Width = 180
          Height = 23
          Style = csDropDownList
          ItemIndex = 1
          TabOrder = 2
          Items.Strings = (
            '10 minutes'
            '30 minutes'
            '1 hour'
            '3 hours'
            '12 hours'
            '24 hours')
        end
      end
      object gbDbSecurity: TGroupBox
        Left = 3
        Top = 160
        Width = 610
        Height = 145
        Caption = #1064#1080#1092#1088#1086#1074#1072#1085#1080#1077#32#1073#1072#1079#1099#32#1076#1072#1085#1085#1099#1093
        TabOrder = 1
        object lbDbMode: TLabel
          Left = 12
          Top = 53
          Width = 50
          Height = 15
          Caption = #1050#1083#1102#1095#58
        end
        object bDbApply: TButton
          Left = 12
          Top = 85
          Width = 180
          Height = 25
          Caption = #1055#1088#1080#1084#1077#1085#1080#1090#1100
          TabOrder = 1
          OnClick = bDbApplyClick
        end
        object bDbExport: TButton
          Left = 200
          Top = 85
          Width = 150
          Height = 25
          Caption = #1069#1082#1089#1087#1086#1088#1090#32#1082#1083#1102#1095#1072
          TabOrder = 3
          OnClick = bDbExportClick
        end
        object bDbImport: TButton
          Left = 358
          Top = 85
          Width = 150
          Height = 25
          Caption = #1048#1084#1087#1086#1088#1090#32#1082#1083#1102#1095#1072
          TabOrder = 4
          OnClick = bDbImportClick
        end
        object lbDbState: TLabel
          Left = 12
          Top = 122
          Width = 380
          Height = 15
          Caption = #1058#1077#1082#1091#1097#1077#1077#32#1089#1086#1089#1090#1086#1103#1085#1080#1077#58#32#1096#1080#1092#1088#1086#1074#1072#1085#1080#1077#32#1074#1099#1082#1083#1102#1095#1077#1085#1086
        end
        object chkDbEncrypt: TCheckBox
          Left = 12
          Top = 22
          Width = 590
          Height = 17
          Caption = #1064#1080#1092#1088#1086#1074#1072#1090#1100#32#1073#1072#1079#1091#32#1076#1072#1085#1085#1099#1093
          TabOrder = 0
          OnClick = chkDbEncryptClick
        end
        object cbDbMode: TComboBox
          Left = 120
          Top = 49
          Width = 180
          Height = 23
          Style = csDropDownList
          TabOrder = 2
          OnSelect = cbDbModeSelect
        end
        object cbDbSaveKey: TComboBox
          Left = 312
          Top = 49
          Width = 290
          Height = 23
          Style = csDropDownList
          TabOrder = 5
          OnSelect = cbDbSaveKeySelect
        end
        object bDbHelp: TButton
          Left = 516
          Top = 85
          Width = 86
          Height = 25
          Caption = #1057#1087#1088#1072#1074#1082#1072
          TabOrder = 6
          OnClick = bDbHelpClick
        end
        object bDbProfiles: TButton
          Left = 404
          Top = 117
          Width = 198
          Height = 25
          Caption = #1055#1088#1086#1092#1080#1083#1080' '#1073#1072#1079'...'
          TabOrder = 7
          OnClick = bDbProfilesClick
        end
      end
    end
    object tsCounters: TTabSheet
      TabVisible = False
      Caption = 'Counters'
      object lvCounters: TListView
        Left = 0
        Top = 0
        Width = 616
        Height = 326
        Align = alClient
        Columns = <
          item
            Caption = 'ID'
            Width = 100
          end
          item
            Caption = 'Name'
            Width = 300
          end
          item
            Caption = 'Value'
            Width = 140
          end>
        HideSelection = False
        ReadOnly = True
        RowSelect = True
        TabOrder = 0
        ViewStyle = vsReport
        OnDeletion = lvCountersDeletion
        OnDblClick = lvCountersDblClick
        OnKeyDown = lvCountersKeyDown
        OnSelectItem = lvCountersSelectItem
      end
      object pCountersButtons: TPanel
        Left = 0
        Top = 326
        Width = 616
        Height = 33
        Align = alBottom
        BevelOuter = bvNone
        TabOrder = 1
        object bCounterReset: TButton
          Left = 3
          Top = 5
          Width = 130
          Height = 25
          Caption = 'Reset selected'
          Enabled = False
          TabOrder = 0
          OnClick = bCounterResetClick
        end
        object bCounterResetAll: TButton
          Left = 139
          Top = 5
          Width = 130
          Height = 25
          Caption = 'Reset all'
          TabOrder = 1
          OnClick = bCounterResetAllClick
        end
        object bCounterGoTo: TButton
          Left = 275
          Top = 5
          Width = 150
          Height = 25
          Caption = 'Go to snippet'
          Enabled = False
          TabOrder = 2
          OnClick = bCounterGoToClick
        end
      end
    end
  end
  object pBottom: TPanel
    Left = 0
    Top = 408
    Width = 800
    Height = 33
    Align = alBottom
    BevelOuter = bvNone
    TabOrder = 1
    object bSave: TButton
      Left = 560
      Top = 6
      Width = 115
      Height = 25
      Caption = #1057#1086#1093#1088#1072#1085#1080#1090#1100
      Default = True
      TabOrder = 0
      OnClick = bSaveClick
    end
    object bCancel: TButton
      Left = 681
      Top = 6
      Width = 110
      Height = 25
      Caption = #1054#1090#1084#1077#1085#1072
      Cancel = True
      TabOrder = 1
      OnClick = bCancelClick
    end
    object bResetAll: TButton
      Left = 0
      Top = 6
      Width = 145
      Height = 25
      Caption = #1057#1073#1088#1086#1089#1080#1090#1100' '#1074#1089#1105
      TabOrder = 2
      OnClick = bResetAllClick
    end
  end
end
