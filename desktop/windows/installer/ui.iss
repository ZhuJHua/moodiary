[Messages]
english.SetupWindowTitle=%1 Setup
chinesesimplified.SetupWindowTitle=%1 安装

[CustomMessages]
AppTitle=Moodiary

english.Version=Version %1
english.Install=Install
english.InstallOptions=Install options
english.Back=Back
english.ChangeFolder=Change
english.DesktopShortcut=Create a desktop shortcut
english.AppRunning=Moodiary is running
english.AppRunningNote=It will be closed before installing.
english.CloseAndInstall=Close and install
english.Installing=Installing
english.Installed=Installation complete
english.OpenApp=Open Moodiary
english.UninstallApp=Uninstall Moodiary
english.KeepDataNote=Your diaries and settings will stay on this computer.
english.DeleteData=Also delete my data
english.DeleteDataNote=Your diaries, media and settings will be permanently deleted.
english.Uninstall=Uninstall
english.UninstallAndDelete=Uninstall and delete data
english.Uninstalling=Uninstalling
english.Uninstalled=Uninstalled
english.DataKept=Your diaries and settings are still on this computer.
english.DataDeleted=Your diaries and settings were permanently deleted.
english.DataLeft=Some data could not be deleted: %1
english.Done=Done

chinesesimplified.Version=版本 %1
chinesesimplified.Install=安装
chinesesimplified.InstallOptions=安装选项
chinesesimplified.Back=返回
chinesesimplified.ChangeFolder=更改
chinesesimplified.DesktopShortcut=创建桌面快捷方式
chinesesimplified.AppRunning=Moodiary 正在运行
chinesesimplified.AppRunningNote=安装前会先关闭它。
chinesesimplified.CloseAndInstall=关闭并安装
chinesesimplified.Installing=正在安装
chinesesimplified.Installed=安装完成
chinesesimplified.OpenApp=打开 Moodiary
chinesesimplified.UninstallApp=卸载 Moodiary
chinesesimplified.KeepDataNote=日记和设置会保留在这台电脑上。
chinesesimplified.DeleteData=同时删除数据
chinesesimplified.DeleteDataNote=日记、图片、音视频和设置将被永久删除。
chinesesimplified.Uninstall=卸载
chinesesimplified.UninstallAndDelete=卸载并删除数据
chinesesimplified.Uninstalling=正在卸载
chinesesimplified.Uninstalled=已卸载
chinesesimplified.DataKept=日记和设置仍保留在这台电脑上。
chinesesimplified.DataDeleted=日记和设置已永久删除。
chinesesimplified.DataLeft=部分数据未能删除：%1
chinesesimplified.Done=完成

[Code]
const
  // Artwork is drawn enlarged; TBitmapImage and TBitmapButton smooth it when scaling down.
  Zoom = 4;
  // TBitmapButton keeps this margin around its image for the focus rectangle.
  FocusMargin = 2;

var
  UiForm: TSetupForm;
  UiPanel: TPanel;
  UiTitle, UiNote: TLabel;
  UiButton, UiLink, UiFolderButton: TBitmapButton;
  UiCheck: TNewCheckBox;
  UiFolder, UiProgress: TBitmapImage;
  UiProgressFill: Integer;
  UninstallConfirmed, UninstallRunning: Boolean;
  UninstallTimer: UINT_PTR;

function GetDpiForSystem: Integer;
  external 'GetDpiForSystem@user32.dll stdcall';
function GetSystemMenu(Wnd: HWND; Revert: BOOL): NativeUInt;
  external 'GetSystemMenu@user32.dll stdcall';
function EnableMenuItem(Menu: NativeUInt; Item, Flags: UINT): Integer;
  external 'EnableMenuItem@user32.dll stdcall';
function SetTimer(Wnd: HWND; Id: UINT_PTR; Elapse: UINT; Callback: NativeInt): UINT_PTR;
  external 'SetTimer@user32.dll stdcall';
function KillTimer(Wnd: HWND; Id: UINT_PTR): BOOL;
  external 'KillTimer@user32.dll stdcall';

{ Drawing: colors are mui's gray theme }

function Px(Value: Integer): Integer;
begin
  Result := (Value * GetDpiForSystem + 48) div 96;
end;

function ThemeColor(const Light, Dark: String): TColor;
begin
  if IsDarkInstallMode then
    Result := StrToColor(Dark)
  else
    Result := StrToColor(Light);
end;

function BackColor: TColor;
begin
  Result := ThemeColor('#ffffff', '#111111');
end;

function TextColor: TColor;
begin
  Result := ThemeColor('#202020', '#eeeeee');
end;

function MutedColor: TColor;
begin
  Result := ThemeColor('#646464', '#b4b4b4');
end;

function LineColor: TColor;
begin
  Result := ThemeColor('#d9d9d9', '#3a3a3a');
end;

procedure FillRound(Bitmap: TBitmap; Inset, Right, Bottom, Radius: Integer; Color: TColor);
begin
  Bitmap.Canvas.Pen.Color := Color;
  Bitmap.Canvas.Brush.Color := Color;
  Bitmap.Canvas.RoundRect(Zoom * Inset, Zoom * Inset, Zoom * Right, Zoom * Bottom,
    Zoom * 2 * Radius, Zoom * 2 * Radius);
end;

procedure StartBitmap(Bitmap: TBitmap; Width, Height: Integer);
begin
  Bitmap.Width := Zoom * Width;
  Bitmap.Height := Zoom * Height;
  FillRound(Bitmap, 0, Width, Height, 0, BackColor);
end;

procedure SetTextStyle(Bitmap: TBitmap; Size: Integer; Bold: Boolean; Color: TColor);
begin
  Bitmap.Canvas.Font.Name := UiPanel.Font.Name;
  Bitmap.Canvas.Font.Height := -Zoom * Px(Size);
  Bitmap.Canvas.Font.Color := Color;
  if Bold then
    Bitmap.Canvas.Font.Style := [fsBold]
  else
    Bitmap.Canvas.Font.Style := [];
end;

procedure DrawButton(Button: TBitmapButton; const Text: String; Size: Integer; Bold: Boolean; Fill, Color: TColor);
var
  Bitmap: TBitmap;
  Width, Height: Integer;
begin
  Button.Caption := Text;
  Width := Button.Width - 2 * FocusMargin;
  Height := Button.Height - 2 * FocusMargin;
  Bitmap := Button.Bitmap;
  StartBitmap(Bitmap, Width, Height);
  FillRound(Bitmap, 0, Width, Height, Px(8), Fill);
  SetTextStyle(Bitmap, Size, Bold, Color);
  Bitmap.Canvas.TextOut((Bitmap.Width - Bitmap.Canvas.TextWidth(Text)) div 2,
    (Bitmap.Height - Bitmap.Canvas.TextHeight(Text)) div 2, Text);
end;

procedure DrawFolder;
var
  Bitmap: TBitmap;
  Text: String;
begin
  Bitmap := UiFolder.Bitmap;
  StartBitmap(Bitmap, UiFolder.Width, UiFolder.Height);
  FillRound(Bitmap, 0, UiFolder.Width, UiFolder.Height, Px(8), LineColor);
  FillRound(Bitmap, Px(1), UiFolder.Width - Px(1), UiFolder.Height - Px(1), Px(7), BackColor);
  SetTextStyle(Bitmap, 13, False, TextColor);
  Text := MinimizePathName(WizardForm.DirEdit.Text, Bitmap.Canvas.Font, Bitmap.Width - Zoom * Px(24));
  Bitmap.Canvas.TextOut(Zoom * Px(12), (Bitmap.Height - Bitmap.Canvas.TextHeight(Text)) div 2, Text);
end;

procedure DrawProgress(Position, Max: Integer);
var
  Fill: Integer;
begin
  if Max <= 0 then
    Fill := 0
  else
    Fill := Round(1.0 * UiProgress.Width * Position / Max);
  if Fill < 0 then
    Fill := 0
  else if Fill > UiProgress.Width then
    Fill := UiProgress.Width;
  if Fill = UiProgressFill then
    Exit;
  UiProgressFill := Fill;
  StartBitmap(UiProgress.Bitmap, UiProgress.Width, UiProgress.Height);
  FillRound(UiProgress.Bitmap, 0, UiProgress.Width, UiProgress.Height, Px(2), LineColor);
  if Fill > 0 then
    FillRound(UiProgress.Bitmap, 0, Fill, UiProgress.Height, Px(2), TextColor);
end;

{ Layout: every page shares one frame, so nothing moves between pages }

function CreateLabel(Top, Height, Size: Integer; Color: TColor): TLabel;
begin
  Result := TLabel.Create(UiForm);
  Result.Parent := UiPanel;
  Result.StyleElements := [];
  Result.Transparent := True;
  Result.ShowAccelChar := False;
  Result.AutoSize := False;
  Result.Alignment := taCenter;
  Result.Font.Height := -Px(Size);
  Result.Font.Color := Color;
  Result.SetBounds(0, Px(Top), UiForm.ClientWidth, Px(Height));
end;

function CreateButton(Left, Top, Width, Height: Integer): TBitmapButton;
begin
  Result := TBitmapButton.Create(UiForm);
  Result.Parent := UiPanel;
  Result.Stretch := True;
  Result.SetBounds(Px(Left) - FocusMargin, Px(Top) - FocusMargin,
    Px(Width) + 2 * FocusMargin, Px(Height) + 2 * FocusMargin);
end;

function CreateImage(Left, Top, Width, Height: Integer): TBitmapImage;
begin
  Result := TBitmapImage.Create(UiForm);
  Result.Parent := UiPanel;
  Result.Stretch := True;
  Result.SetBounds(Px(Left), Px(Top), Px(Width), Px(Height));
end;

// TBitmapButton only handles Space itself.
procedure UiKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  Button: TBitmapButton;
begin
  if (Key = 13) and (UiForm.ActiveControl is TBitmapButton) then begin
    Button := TBitmapButton(UiForm.ActiveControl);
    Button.OnClick(Button);
  end;
end;

procedure BuildUi(Form: TSetupForm; const IconFile, CheckCaption: String);
var
  Logo: TBitmapImage;
  CheckWidth: Integer;
begin
  UiForm := Form;
  UiForm.ClientWidth := Px(480);
  UiForm.ClientHeight := Px(368);
  UiForm.KeyPreview := True;
  UiForm.OnKeyDown := @UiKeyDown;

  UiPanel := TPanel.Create(UiForm);
  UiPanel.Parent := UiForm;
  UiPanel.StyleElements := [];
  UiPanel.ParentBackground := False;
  UiPanel.BevelOuter := bvNone;
  UiPanel.Color := BackColor;
  UiPanel.Align := alClient;

  Logo := CreateImage(204, 40, 72, 72);
  InitializeBitmapImageFromIcon(Logo, IconFile, clNone, [256]);
  // The call above resizes the control to the size it loaded.
  Logo.SetBounds(Px(204), Px(40), Px(72), Px(72));

  UiTitle := CreateLabel(128, 32, 24, TextColor);
  UiTitle.Font.Style := [fsBold];
  UiNote := CreateLabel(164, 20, 14, MutedColor);
  UiProgress := CreateImage(110, 210, 260, 4);
  UiButton := CreateButton(110, 264, 260, 44);
  UiLink := CreateButton(160, 316, 160, 32);

  UiNote.AutoSize := True;
  UiNote.Caption := CheckCaption;
  CheckWidth := UiNote.Width + Px(24);
  UiNote.AutoSize := False;
  UiNote.SetBounds(0, Px(164), UiForm.ClientWidth, Px(20));

  UiCheck := TNewCheckBox.Create(UiForm);
  UiCheck.Parent := UiPanel;
  UiCheck.Font.Height := -Px(14);
  UiCheck.Caption := CheckCaption;
  UiCheck.SetBounds((UiForm.ClientWidth - CheckWidth) div 2, Px(216), CheckWidth, Px(32));
end;

procedure ShowPage(const Title, Note, Action, Link: String; Options: Boolean);
begin
  UiTitle.Caption := CustomMessage(Title);
  UiNote.Caption := Note;
  UiNote.Font.Color := MutedColor;
  UiCheck.Visible := Options;
  UiButton.Visible := Action <> '';
  if Action <> '' then
    DrawButton(UiButton, CustomMessage(Action), 15, True, TextColor, ThemeColor('#fcfcfc', '#111111'));
  UiLink.Visible := Link <> '';
  if Link <> '' then
    DrawButton(UiLink, CustomMessage(Link), 13, False, BackColor, MutedColor);
  UiProgress.Visible := Action = '';
  if Action = '' then begin
    UiProgressFill := -1;
    DrawProgress(0, 1);
  end;
end;

{ Setup: UiPanel covers the native wizard, which still runs the installation }

procedure ShowNativeWizard(Native: Boolean);
begin
  UiPanel.Visible := not Native;
  // The native buttons stay visible under the panel because Setup only honors the window's
  // close button while CancelButton can take the focus.
  WizardForm.OuterNotebook.Visible := Native;
  WizardForm.BackButton.TabStop := Native;
  WizardForm.NextButton.TabStop := Native;
  WizardForm.NextButton.Default := Native;
  WizardForm.CancelButton.TabStop := Native;
end;

procedure ShowInstallPage(const Title, Note, Action, Link: String; Options: Boolean);
begin
  ShowNativeWizard(False);
  UiFolder.Visible := Options;
  UiFolderButton.Visible := Options and (WizardForm.PrevAppDir = '');
  ShowPage(Title, Note, Action, Link, Options);
end;

procedure ShowStartPage;
begin
  ShowInstallPage('AppTitle', FmtMessage(CustomMessage('Version'), ['{#AppVersion}']), 'Install', 'InstallOptions', False);
end;

procedure LinkClick(Sender: TObject);
begin
  if UiCheck.Visible then
    ShowStartPage
  else
    ShowInstallPage('InstallOptions', '', 'Install', 'Back', True);
end;

procedure FolderClick(Sender: TObject);
begin
  WizardForm.DirBrowseButton.OnClick(WizardForm.DirBrowseButton);
  DrawFolder;
end;

// Steps through the native pages, stopping where one refuses to continue.
procedure ContinueClick(Sender: TObject);
var
  PageID: Integer;
begin
  repeat
    PageID := WizardForm.CurPageID;
    WizardForm.NextButton.OnClick(WizardForm.NextButton);
  until (WizardForm.CurPageID = PageID) or (WizardForm.CurPageID > wpReady);
end;

procedure FinishedClose(Sender: TObject; var Action: TCloseAction);
begin
  Action := caNone;
  WizardForm.RunList.Checked[0] := False;
  WizardForm.NextButton.OnClick(WizardForm.NextButton);
end;

procedure InitializeWizard;
var
  FolderWidth: Integer;
begin
  if WizardSilent then
    Exit;
  ExtractTemporaryFile('app_icon.ico');
  BuildUi(WizardForm, ExpandConstant('{tmp}\app_icon.ico'), CustomMessage('DesktopShortcut'));
  UiCheck.Checked := FileExists(ExpandConstant('{autodesktop}\Moodiary.lnk'));
  UiButton.OnClick := @ContinueClick;
  UiLink.OnClick := @LinkClick;

  // Upgrades stay in the folder of the existing installation.
  FolderWidth := 400;
  if WizardForm.PrevAppDir = '' then
    FolderWidth := 312;
  UiFolder := CreateImage(40, 172, FolderWidth, 36);
  DrawFolder;
  UiFolderButton := CreateButton(360, 172, 80, 36);
  DrawButton(UiFolderButton, CustomMessage('ChangeFolder'), 14, True, ThemeColor('#f0f0f0', '#222222'), TextColor);
  UiFolderButton.OnClick := @FolderClick;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if UiForm = nil then
    Exit;
  case CurPageID of
    wpWelcome:
      ShowStartPage;
    wpSelectTasks:
      if UiCheck.Checked then
        WizardSelectTasks('desktopicon')
      else
        WizardSelectTasks('!desktopicon');
    wpPreparing:
      if WizardForm.PreparingMemo.Visible then begin
        WizardForm.PreparingYesRadio.Checked := True;
        ShowInstallPage('AppRunning', CustomMessage('AppRunningNote'), 'CloseAndInstall', '', False);
      end else if WizardForm.PreparingLabel.Visible then
        ShowNativeWizard(True)
      else
        ShowInstallPage('Installing', '', '', '', False);
    wpInstalling:
      ShowInstallPage('Installing', '', '', '', False);
    wpFinished:
      if WizardForm.YesRadio.Visible then
        ShowNativeWizard(True)
      else begin
        ShowInstallPage('Installed', '', 'OpenApp', '', False);
        // Setup disables the close button here: SC_CLOSE, MF_ENABLED.
        EnableMenuItem(GetSystemMenu(WizardForm.Handle, False), $F060, 0);
        WizardForm.OnClose := @FinishedClose;
      end;
  end;
  if UiPanel.Visible and UiButton.Visible then
    UiForm.ActiveControl := UiButton;
end;

procedure CurInstallProgressChanged(CurProgress, MaxProgress: Integer);
begin
  if UiForm <> nil then
    DrawProgress(CurProgress, MaxProgress);
end;

procedure CancelButtonClick(CurPageID: Integer; var Cancel, Confirm: Boolean);
begin
  Confirm := Confirm and (CurPageID = wpInstalling);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  // Silent mode turns off Uninstall's own dialogs; /UI shows ours. QuietUninstallString stays without a UI.
  if CurStep = ssPostInstall then
    RegWriteStringValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Uninstall\{#AppId}_is1',
      'UninstallString', '"' + ExpandConstant('{uninstallexe}') + '" /VERYSILENT /NORESTART /UI');
end;

{ Uninstall: keeps the data unless the user opts in to deleting it }

procedure ShowUninstallPage(Sender: TObject);
begin
  if not UiCheck.Checked then
    ShowPage('UninstallApp', CustomMessage('KeepDataNote'), 'Uninstall', '', True)
  else begin
    ShowPage('UninstallApp', CustomMessage('DeleteDataNote'), 'UninstallAndDelete', '', True);
    UiNote.Font.Color := ThemeColor('#ce2c31', '#ff9592');
    DrawButton(UiButton, CustomMessage('UninstallAndDelete'), 15, True, StrToColor('#ce2c31'), clWhite);
  end;
end;

procedure UninstallButtonClick(Sender: TObject);
begin
  UninstallConfirmed := True;
  UiForm.Close;
end;

procedure UninstallCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := not UninstallRunning;
end;

function HasSwitch(const Switch: String): Boolean;
var
  I: Integer;
begin
  for I := 1 to ParamCount do
    if CompareText(ParamStr(I), Switch) = 0 then begin
      Result := True;
      Exit;
    end;
  Result := False;
end;

function InitializeUninstall: Boolean;
var
  ErrorCode: Integer;
begin
  // Direct launches of unins000.exe lack /VERYSILENT /UI; re-exec into the custom UI.
  if (not UninstallSilent) and
     Exec(ExpandConstant('{uninstallexe}'), '/VERYSILENT /NORESTART /UI', '', SW_SHOWNORMAL, ewNoWait, ErrorCode) then begin
    Result := False;
    Exit;
  end;

  Result := True;
  // AppMutex would also abort silent upgrades before CloseApplications can close the app.
  while Result and CheckForMutexes('Local\cn.yooss.moodiary.desktop') do
    Result := SuppressibleMsgBox(
      FmtMessage(SetupMessage(msgUninstallAppRunningError), ['Moodiary']),
      mbError, MB_OKCANCEL, IDCANCEL) = IDOK;

  if Result and HasSwitch('/UI') then begin
    BuildUi(CreateCustomForm(480, 368, True, True), ExpandConstant('{app}\app_icon.ico'), CustomMessage('DeleteData'));
    UiForm.Caption := FmtMessage(SetupMessage(msgUninstallAppFullTitle), ['Moodiary']);
    UiForm.OnCloseQuery := @UninstallCloseQuery;
    UiButton.OnClick := @UninstallButtonClick;
    UiCheck.OnClick := @ShowUninstallPage;
    ShowUninstallPage(nil);
    UiForm.ActiveControl := UiButton;
    UiForm.ShowModal;
    Result := UninstallConfirmed;
  end;
end;

procedure UninstallTick(Wnd: HWND; Msg: UINT; Id: UINT_PTR; Time: DWORD);
begin
  DrawProgress(UninstallProgressForm.ProgressBar.Position, UninstallProgressForm.ProgressBar.Max);
end;

procedure InitializeUninstallProgressForm;
begin
  if UiForm = nil then
    Exit;
  UninstallRunning := True;
  ShowPage('Uninstalling', '', '', '', False);
  UiForm.Show;
  UninstallTimer := SetTimer(0, 0, 50, CreateCallback(@UninstallTick));
end;

function DeleteUserData: String;
var
  DataDir, LocalDir, SecureDir, SecureParent: String;
begin
  DataDir := ExpandConstant('{userappdata}\Moodiary');
  LocalDir := ExpandConstant('{localappdata}\Moodiary');
  // flutter_secure_storage_windows falls back to placeholder_company when CompanyName is omitted.
  SecureParent := ExpandConstant('{userappdata}\placeholder_company');
  SecureDir := SecureParent + '\Moodiary';
  DelTree(DataDir, True, True, True);
  DelTree(LocalDir, True, True, True);
  DelTree(SecureDir, True, True, True);
  RemoveDir(SecureParent);
  if DirExists(DataDir) then
    Result := FmtMessage(CustomMessage('DataLeft'), [DataDir])
  else if DirExists(LocalDir) then
    Result := FmtMessage(CustomMessage('DataLeft'), [LocalDir])
  else if DirExists(SecureDir) then
    Result := FmtMessage(CustomMessage('DataLeft'), [SecureDir])
  else
    Result := CustomMessage('DataDeleted');
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Note: String;
begin
  if (UiForm = nil) or (CurUninstallStep <> usPostUninstall) then
    Exit;
  KillTimer(0, UninstallTimer);
  Note := CustomMessage('DataKept');
  if UiCheck.Checked then
    Note := DeleteUserData;
  UninstallRunning := False;
  UiForm.Hide;
  ShowPage('Uninstalled', Note, 'Done', '', False);
  UiForm.ActiveControl := UiButton;
  UiForm.ShowModal;
end;
