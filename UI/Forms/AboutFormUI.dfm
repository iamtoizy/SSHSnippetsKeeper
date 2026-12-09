object AboutForm: TAboutForm
  Left = 0
  Top = 0
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'About'
  ClientHeight = 262
  ClientWidth = 420
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  Position = poMainFormCenter
  PixelsPerInch = 96
  TextHeight = 15
  object pIcon: TPanel
    Left = 16
    Top = 16
    Width = 48
    Height = 48
    BevelOuter = bvNone
    TabOrder = 0
    object imIcon: TImage
      Left = 0
      Top = 0
      Width = 48
      Height = 48
      Stretch = True
    end
  end
  object lblTitle: TLabel
    Left = 76
    Top = 16
    Width = 328
    Height = 23
    AutoSize = False
    Caption = 'SSH Snippets Keeper'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -16
    Font.Name = 'Segoe UI'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object lblVersion: TLabel
    Left = 76
    Top = 43
    Width = 328
    Height = 19
    AutoSize = False
    Caption = 'version'
    ShowHint = True
    ParentShowHint = False
    OnClick = lblVersionClick
  end
  object memDescription: TMemo
    Left = 16
    Top = 76
    Width = 388
    Height = 84
    TabStop = False
    BevelInner = bvNone
    BevelOuter = bvNone
    BorderStyle = bsNone
    Color = clBtnFace
    Lines.Strings = (
      'description'
    )
    ReadOnly = True
    TabOrder = 1
  end
  object lblCopyright: TLabel
    Left = 16
    Top = 170
    Width = 388
    Height = 15
    AutoSize = False
    Caption = 'copyright'
  end
  object lblEmail: TLabel
    Left = 16
    Top = 191
    Width = 388
    Height = 15
    AutoSize = False
    Caption = 'email'
    ShowHint = True
    ParentShowHint = False
    OnClick = lblEmailClick
  end
  object btnClose: TButton
    Left = 264
    Top = 220
    Width = 140
    Height = 25
    Cancel = True
    Caption = 'Close'
    ModalResult = 8
    TabOrder = 2
  end
end
