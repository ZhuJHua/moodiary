[Messages]
english.SetupWindowTitle=%1 Setup
chinesesimplified.SetupWindowTitle=%1 安装

[CustomMessages]
AppTitle=Moodiary

english.Version=Version %1
english.Install=Install
english.InstallOptions=Install options
english.InstallLocation=Install location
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
english.KeepDataNote=Your entries and settings will stay on this computer.
english.DeleteData=Also delete my data
english.DeleteDataNote=Your entries, media and settings will be permanently deleted.
english.Uninstall=Uninstall
english.UninstallAndDelete=Uninstall and delete data
english.Uninstalling=Uninstalling
english.Uninstalled=Uninstalled
english.DataKept=Your entries and settings are still on this computer.
english.DataDeleted=Your entries and settings were permanently deleted.
english.DataLeft=Some data could not be deleted: %1
english.Done=Done

chinesesimplified.Version=版本 %1
chinesesimplified.Install=安装
chinesesimplified.InstallOptions=安装选项
chinesesimplified.InstallLocation=安装位置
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
  // Shapes are drawn enlarged and scaled down to smooth their edges.
  Zoom = 4;
  // TBitmapButton keeps this margin around its image for the focus rectangle.
  FocusMargin = 2;
  // Everything except the centered titles shares one column.
  ColumnLeft = 90;
  ColumnWidth = 300;

type
  TCaptionOptions = record
    Flags, Mask: DWORD;
  end;

var
  UiForm: TSetupForm;
  UiPanel: TPanel;
  UiTitle, UiNote, UiFolderLabel: TLabel;
  UiButton, UiLink, UiCheck, UiFolder: TBitmapButton;
  UiHero, UiProgress: TBitmapImage;
  UiShape: TBitmap;
  UiProgressFill: Integer;
  UiChecked: Boolean;
  UninstallConfirmed, UninstallRunning: Boolean;
  UninstallTimer: UINT_PTR;

function GetDpiForSystem: Integer;
  external 'GetDpiForSystem@user32.dll stdcall';
function SetStretchBltMode(DC: HDC; Mode: Integer): Integer;
  external 'SetStretchBltMode@gdi32.dll stdcall';
function StretchBlt(Target: HDC; X, Y, Width, Height: Integer;
  Source: HDC; SourceX, SourceY, SourceWidth, SourceHeight: Integer; Operation: DWORD): BOOL;
  external 'StretchBlt@gdi32.dll stdcall';
function DwmSetWindowAttribute(Wnd: HWND; Attribute: DWORD; var Value: Integer; Size: DWORD): Integer;
  external 'DwmSetWindowAttribute@dwmapi.dll stdcall';
function SetWindowThemeAttribute(Wnd: HWND; Kind: Integer; var Options: TCaptionOptions; Size: DWORD): Integer;
  external 'SetWindowThemeAttribute@uxtheme.dll stdcall';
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

procedure FillRound(Left, Top, Width, Height, Radius: Integer; Color: TColor);
begin
  UiShape.Canvas.Pen.Color := Color;
  UiShape.Canvas.Pen.Width := 1;
  UiShape.Canvas.Brush.Color := Color;
  UiShape.Canvas.RoundRect(Zoom * Left, Zoom * Top, Zoom * (Left + Width), Zoom * (Top + Height),
    Zoom * 2 * Radius, Zoom * 2 * Radius);
end;

procedure StartShape(Width, Height: Integer);
begin
  UiShape.Width := Zoom * Width;
  UiShape.Height := Zoom * Height;
  FillRound(0, 0, Width, Height, 0, BackColor);
end;

procedure FinishShape(Bitmap: TBitmap);
begin
  Bitmap.Width := UiShape.Width div Zoom;
  Bitmap.Height := UiShape.Height div Zoom;
  // HALFTONE, SRCCOPY.
  SetStretchBltMode(Bitmap.Canvas.Handle, 4);
  StretchBlt(Bitmap.Canvas.Handle, 0, 0, Bitmap.Width, Bitmap.Height,
    UiShape.Canvas.Handle, 0, 0, UiShape.Width, UiShape.Height, $00CC0020);
end;

procedure SetTextStyle(Bitmap: TBitmap; Size: Integer; Bold: Boolean; Fill, Color: TColor);
begin
  Bitmap.Canvas.Brush.Color := Fill;
  Bitmap.Canvas.Font.Name := UiPanel.Font.Name;
  Bitmap.Canvas.Font.Height := -Px(Size);
  Bitmap.Canvas.Font.Color := Color;
  if Bold then
    Bitmap.Canvas.Font.Style := [fsBold]
  else
    Bitmap.Canvas.Font.Style := [];
end;

procedure DrawLine(Bitmap: TBitmap; Left: Integer; const Text: String);
begin
  Bitmap.Canvas.TextOut(Left, (Bitmap.Height - Bitmap.Canvas.TextHeight(Text)) div 2, Text);
end;

procedure DrawButton(Button: TBitmapButton; const Text: String; Size: Integer; Bold: Boolean; Fill, Color: TColor);
var
  Bitmap: TBitmap;
begin
  Button.Caption := Text;
  Bitmap := Button.Bitmap;
  StartShape(Button.Width - 2 * FocusMargin, Button.Height - 2 * FocusMargin);
  FillRound(0, 0, Button.Width - 2 * FocusMargin, Button.Height - 2 * FocusMargin, Px(8), Fill);
  FinishShape(Bitmap);
  SetTextStyle(Bitmap, Size, Bold, Fill, Color);
  DrawLine(Bitmap, (Bitmap.Width - Bitmap.Canvas.TextWidth(Text)) div 2, Text);
  Button.Invalidate;
end;

procedure DrawFolder;
var
  Bitmap: TBitmap;
  Text, Change: String;
  Width, Height, Free: Integer;
begin
  Width := UiFolder.Width - 2 * FocusMargin;
  Height := UiFolder.Height - 2 * FocusMargin;
  Bitmap := UiFolder.Bitmap;
  StartShape(Width, Height);
  FillRound(0, 0, Width, Height, Px(8), LineColor);
  FillRound(Px(1), Px(1), Width - 2 * Px(1), Height - 2 * Px(1), Px(7), BackColor);
  FinishShape(Bitmap);
  Free := Width - 2 * Px(12);
  // Upgrades stay in the folder of the existing installation.
  if WizardForm.PrevAppDir = '' then begin
    Change := CustomMessage('ChangeFolder');
    SetTextStyle(Bitmap, 13, True, BackColor, TextColor);
    Free := Free - Bitmap.Canvas.TextWidth(Change);
    DrawLine(Bitmap, Px(12) + Free, Change);
    Free := Free - Px(12);
  end;
  SetTextStyle(Bitmap, 13, False, BackColor, MutedColor);
  Text := MinimizePathName(WizardForm.DirEdit.Text, Bitmap.Canvas.Font, Free);
  DrawLine(Bitmap, Px(12), Text);
  UiFolder.Caption := CustomMessage('InstallLocation') + ' ' + WizardForm.DirEdit.Text;
  UiFolder.Invalidate;
end;

procedure DrawCheck;
var
  Bitmap: TBitmap;
  Height, Top: Integer;
begin
  Height := UiCheck.Height - 2 * FocusMargin;
  Top := (Height - Px(16)) div 2;
  Bitmap := UiCheck.Bitmap;
  StartShape(UiCheck.Width - 2 * FocusMargin, Height);
  if UiChecked then begin
    FillRound(0, Top, Px(16), Px(16), Px(4), TextColor);
    UiShape.Canvas.Pen.Color := BackColor;
    UiShape.Canvas.Pen.Width := Zoom * Px(2);
    UiShape.Canvas.MoveTo(Zoom * Px(4), Zoom * (Top + Px(8)));
    UiShape.Canvas.LineTo(Zoom * Px(7), Zoom * (Top + Px(11)));
    UiShape.Canvas.LineTo(Zoom * Px(12), Zoom * (Top + Px(5)));
  end else begin
    FillRound(0, Top, Px(16), Px(16), Px(4), ThemeColor('#bbbbbb', '#606060'));
    FillRound(Px(1), Top + Px(1), Px(16) - 2 * Px(1), Px(16) - 2 * Px(1), Px(3), BackColor);
  end;
  FinishShape(Bitmap);
  SetTextStyle(Bitmap, 14, False, BackColor, TextColor);
  DrawLine(Bitmap, Px(24), UiCheck.Caption);
  UiCheck.Invalidate;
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
  StartShape(UiProgress.Width, UiProgress.Height);
  FillRound(0, 0, UiProgress.Width, UiProgress.Height, Px(2), LineColor);
  if Fill > 0 then
    FillRound(0, 0, Fill, UiProgress.Height, Px(2), TextColor);
  FinishShape(UiProgress.Bitmap);
  UiProgress.Invalidate;
end;

{ Layout: every page shares one frame, so the buttons never move }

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
  Result.SetBounds(Px(Left) - FocusMargin, Px(Top) - FocusMargin,
    Px(Width) + 2 * FocusMargin, Px(Height) + 2 * FocusMargin);
end;

function CreateImage(Left, Top, Width, Height: Integer): TBitmapImage;
begin
  Result := TBitmapImage.Create(UiForm);
  Result.Parent := UiPanel;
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

// Leaves only the native window buttons, on the color of the page. Windows 10 keeps its own title bar color.
procedure BlendTitleBar;
var
  Color: Integer;
  Options: TCaptionOptions;
begin
  // DWMWA_CAPTION_COLOR.
  Color := BackColor;
  DwmSetWindowAttribute(UiForm.Handle, 35, Color, 4);
  // WTA_NONCLIENT, WTNCA_NODRAWCAPTION or WTNCA_NODRAWICON; the taskbar still shows both.
  Options.Flags := 3;
  Options.Mask := 3;
  SetWindowThemeAttribute(UiForm.Handle, 1, Options, 8);
end;

procedure ShowHero(const Folder, Name: String; Size: Integer);
var
  Path: String;
begin
  Path := Folder + '\' + Name;
  if not FileExists(Path) then
    Exit;
  UiHero.PngImage.LoadFromFile(Path);
  UiHero.SetBounds((UiForm.ClientWidth - Px(Size)) div 2, Px(80) - Px(Size) div 2, Px(Size), Px(Size));
end;

function ArtName(const Name: String): String;
begin
  if IsDarkInstallMode then
    Result := Name + '_dark.png'
  else
    Result := Name + '_light.png';
end;

procedure BuildUi(Form: TSetupForm; const CheckCaption: String);
begin
  UiForm := Form;
  UiForm.ClientWidth := Px(480);
  UiForm.ClientHeight := Px(376);
  UiForm.KeyPreview := True;
  UiForm.OnKeyDown := @UiKeyDown;
  BlendTitleBar;

  UiPanel := TPanel.Create(UiForm);
  UiPanel.Parent := UiForm;
  UiPanel.StyleElements := [];
  UiPanel.ParentBackground := False;
  UiPanel.BevelOuter := bvNone;
  UiPanel.Color := BackColor;
  UiPanel.Align := alClient;

  UiShape := TBitmap.Create;
  UiHero := CreateImage(192, 32, 96, 96);
  UiHero.BackColor := BackColor;
  UiHero.Stretch := True;
  UiTitle := CreateLabel(148, 32, 24, TextColor);
  UiTitle.Font.Style := [fsBold];
  UiNote := CreateLabel(184, 20, 14, MutedColor);
  UiProgress := CreateImage(ColumnLeft, 236, ColumnWidth, 4);
  UiButton := CreateButton(ColumnLeft, 272, ColumnWidth, 44);
  UiLink := CreateButton(160, 324, 160, 32);

  UiCheck := CreateButton(ColumnLeft, 220, ColumnWidth, 32);
  UiCheck.Caption := CheckCaption;
  SetTextStyle(UiCheck.Bitmap, 14, False, BackColor, TextColor);
  UiCheck.Width := UiCheck.Bitmap.Canvas.TextWidth(CheckCaption) + Px(24) + 2 * FocusMargin;
end;

procedure ShowPage(const Title, Note, Action, Link: String; Options: Boolean);
begin
  UiTitle.Caption := CustomMessage(Title);
  UiNote.Caption := Note;
  UiNote.Font.Color := MutedColor;
  UiCheck.Visible := Options;
  if Options then
    DrawCheck;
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
  // Moving transparent TLabel controls across pages does not erase their old area on UiPanel.
  UiPanel.Invalidate;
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
  // The options take the place of the artwork.
  UiHero.Visible := not Options;
  UiFolderLabel.Visible := Options;
  UiFolder.Visible := Options;
  if Options then
    UiTitle.Top := Px(40)
  else
    UiTitle.Top := Px(148);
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

procedure CheckClick(Sender: TObject);
begin
  UiChecked := not UiChecked;
  DrawCheck;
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

procedure ShowSetupHero(const Name: String; Size: Integer);
begin
  ExtractTemporaryFile(ArtName(Name));
  ShowHero(ExpandConstant('{tmp}'), ArtName(Name), Size);
end;

procedure InitializeWizard;
begin
  if WizardSilent then
    Exit;
  BuildUi(WizardForm, CustomMessage('DesktopShortcut'));
  ShowSetupHero('logo', 96);
  UiButton.OnClick := @ContinueClick;
  UiLink.OnClick := @LinkClick;
  UiCheck.Top := Px(182) - FocusMargin;
  UiCheck.OnClick := @CheckClick;
  UiChecked := FileExists(ExpandConstant('{autodesktop}\Moodiary.lnk'));

  UiFolderLabel := CreateLabel(104, 20, 13, MutedColor);
  UiFolderLabel.Alignment := taLeftJustify;
  UiFolderLabel.Left := Px(ColumnLeft);
  UiFolderLabel.Width := Px(ColumnWidth);
  UiFolderLabel.Caption := CustomMessage('InstallLocation');
  UiFolder := CreateButton(ColumnLeft, 130, ColumnWidth, 40);
  UiFolder.Enabled := WizardForm.PrevAppDir = '';
  UiFolder.OnClick := @FolderClick;
  DrawFolder;
end;

procedure CurPageChanged(CurPageID: Integer);
begin
  if UiForm = nil then
    Exit;
  case CurPageID of
    wpWelcome:
      ShowStartPage;
    wpSelectTasks:
      if UiChecked then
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
        ShowSetupHero('smile', 72);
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

procedure ShowUninstallPage;
begin
  if not UiChecked then
    ShowPage('UninstallApp', CustomMessage('KeepDataNote'), 'Uninstall', '', True)
  else begin
    ShowPage('UninstallApp', CustomMessage('DeleteDataNote'), 'UninstallAndDelete', '', True);
    UiNote.Font.Color := ThemeColor('#ce2c31', '#ff9592');
    DrawButton(UiButton, CustomMessage('UninstallAndDelete'), 15, True, StrToColor('#ce2c31'), clWhite);
  end;
end;

procedure DeleteDataClick(Sender: TObject);
begin
  UiChecked := not UiChecked;
  ShowUninstallPage;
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
    BuildUi(CreateCustomForm(480, 376, True, True), CustomMessage('DeleteData'));
    ShowHero(ExpandConstant('{app}\installer'), ArtName('frown'), 72);
    UiForm.Caption := FmtMessage(SetupMessage(msgUninstallAppFullTitle), ['Moodiary']);
    UiCheck.Left := (UiForm.ClientWidth - UiCheck.Width) div 2;
    UiForm.OnCloseQuery := @UninstallCloseQuery;
    UiButton.OnClick := @UninstallButtonClick;
    UiCheck.OnClick := @DeleteDataClick;
    ShowUninstallPage;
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
  if UiChecked then
    Note := DeleteUserData;
  UninstallRunning := False;
  UiForm.Hide;
  ShowPage('Uninstalled', Note, 'Done', '', False);
  UiForm.ActiveControl := UiButton;
  UiForm.ShowModal;
end;
