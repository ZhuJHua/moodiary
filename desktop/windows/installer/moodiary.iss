#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef AppBuild
  #define AppBuild "0"
#endif

[Setup]
AppId={{7E4B6C92-3F1D-4A85-9C2E-8B5F1D4A6E31}
AppName=Moodiary
AppVersion={#AppVersion}
AppVerName=Moodiary {#AppVersion}
AppPublisher=ZhuJHua
AppPublisherURL=https://github.com/ZhuJHua/moodiary
AppSupportURL=https://github.com/ZhuJHua/moodiary/issues
AppUpdatesURL=https://github.com/ZhuJHua/moodiary/releases
VersionInfoVersion={#AppVersion}.{#AppBuild}
VersionInfoProductVersion={#AppVersion}
VersionInfoCopyright=Copyright (C) 2026 ZhuJHua
DefaultDirName={autopf}\Moodiary
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\Moodiary.exe
UninstallDisplayName=Moodiary
OutputDir=..\..\build\windows\release
OutputBaseFilename=moodiary-{#AppVersion}-windows-x64-setup
SolidCompression=yes
WizardStyle=modern
ShowLanguageDialog=auto
CloseApplications=yes
CloseApplicationsFilter=*.exe
RestartApplications=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "chinesesimplified"; MessagesFile: "ChineseSimplified.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[InstallDelete]
; Clear previous Flutter assets/AOT data on upgrades without touching %APPDATA%\Moodiary.
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Moodiary"; Filename: "{app}\Moodiary.exe"; AppUserModelID: "cn.yooss.moodiary"
Name: "{autodesktop}\Moodiary"; Filename: "{app}\Moodiary.exe"; AppUserModelID: "cn.yooss.moodiary"; Tasks: desktopicon

[Registry]
; Registered by the app at runtime.
Root: HKCU; Subkey: "Software\Classes\AppUserModelId\cn.yooss.moodiary"; Flags: dontcreatekey uninsdeletekey

[Run]
Filename: "{app}\Moodiary.exe"; Description: "{cm:LaunchProgram,Moodiary}"; Flags: nowait postinstall skipifsilent

[Code]
// AppMutex would also abort silent upgrades before CloseApplications can close the app.
function InitializeUninstall(): Boolean;
begin
  Result := True;
  while Result and CheckForMutexes('Local\cn.yooss.moodiary.desktop') do
    Result := SuppressibleMsgBox(
      FmtMessage(SetupMessage(msgUninstallAppRunningError), ['Moodiary']),
      mbError, MB_OKCANCEL, IDCANCEL) = IDOK;
end;
