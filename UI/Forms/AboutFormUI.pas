unit AboutFormUI;

interface

uses
    BaseFormUI,
    Core.Interfaces.App,
    System.Classes,
    System.SysUtils,
    System.UITypes,
    Vcl.Controls,
    Vcl.ExtCtrls,
    Vcl.Forms,
    Vcl.Graphics,
    Vcl.StdCtrls,
    Winapi.Windows
    ;

type
    TAboutForm = class(TEscapeCloseForm)
        pIcon: TPanel;
        imIcon: TImage;
        lblTitle: TLabel;
        lblVersion: TLabel;
        memDescription: TMemo;
        lblCopyright: TLabel;
        lblEmail: TLabel;
        btnClose: TButton;
        procedure lblVersionClick(Sender: TObject);
        procedure lblEmailClick(Sender: TObject);
    private
        procedure OpenEmail;
        procedure LoadAppIcon;
    protected
        procedure DoInitialize; override;
    public
        class procedure Execute(Owner: TComponent; AppContext: IAppContext); static;
    end;

implementation

uses
    Common.AppVersion,
    Common.Helpers,
    Common.Localization,
    Winapi.ShellAPI
    ;

{$R *.dfm}

const
    APP_TITLE = 'SSH Snippets Keeper';

class procedure TAboutForm.Execute(Owner: TComponent; AppContext: IAppContext);
var
    Form: TAboutForm;
begin
    Form := TAboutForm.Create(Owner);
    try
        Form.Initialize(AppContext);
        Form.ShowModal;
    finally
        Form.Free;
    end;
end;

procedure TAboutForm.LoadAppIcon;
var
    Icon: TIcon;
begin
    Icon := TIcon.Create;
    try
        Icon.Handle := LoadIcon(HInstance, 'MAINICON');
        if Icon.Handle <> 0 then
            imIcon.Picture.Icon.Assign(Icon)
        else
            pIcon.Visible := False;
    finally
        Icon.Free;
    end;
end;

procedure TAboutForm.DoInitialize;
begin
    Caption := TUIStateLoader.GetMessage('About.Caption');
    lblTitle.Caption := APP_TITLE;
    lblVersion.Caption := GetAppVersionInfo;
    lblVersion.Hint := TUIStateLoader.GetMessage('About.VersionHint');
    lblVersion.ShowHint := lblVersion.Hint <> '';
    memDescription.Text := TUIStateLoader.GetMessage('About.Description');
    lblCopyright.Caption := TUIStateLoader.GetMessage('About.Copyright');
    lblEmail.Caption := TUIStateLoader.GetMessage('About.Email');
    lblEmail.Hint := TUIStateLoader.GetMessage('About.EmailHint');
    lblEmail.ShowHint := lblEmail.Hint <> '';
    btnClose.Caption := TUIStateLoader.GetMessage('Common.Close');
    lblVersion.Cursor := crHandPoint;
    lblEmail.Cursor := crHandPoint;
    LoadAppIcon;
end;

procedure TAboutForm.lblVersionClick(Sender: TObject);
begin
    CopyToClipboardSecure(GetAppVersionInfo);
    ShowSimpleToast(TUIStateLoader.GetMessage('Common.CopiedToClipboard'));
end;

procedure TAboutForm.lblEmailClick(Sender: TObject);
begin
    OpenEmail;
end;

procedure TAboutForm.OpenEmail;
var
    Mailto: string;
begin
    Mailto := TUIStateLoader.GetMessage('About.Email');
    // Если ключ не локализован (заглушка) - mailto не собираем
    if Mailto.StartsWith('[ERROR:') then
        Exit;

    if ShellExecute(0, 'open', PWideChar('mailto:' + Mailto), nil, nil, SW_SHOWNORMAL) <= 32 then
        ShowSimpleToast(TUIStateLoader.GetMessage('Common.HelpLinkOpenFailed'));
end;

end.
