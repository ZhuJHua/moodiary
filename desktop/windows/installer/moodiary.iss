#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifndef AppBuild
  #define AppBuild "0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\build\windows\release"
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
VersionInfoCompany=ZhuJHua
VersionInfoDescription=Moodiary Setup
VersionInfoCopyright=Copyright (C) 2026 ZhuJHua
DefaultDirName={autopf}\Moodiary
DefaultGroupName=Moodiary
DisableProgramGroupPage=yes
DisableReadyPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\Moodiary.exe
UninstallDisplayName=Moodiary
OutputDir={#OutputDir}
OutputBaseFilename=moodiary-{#AppVersion}-windows-x64-setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern dynamic slate
WizardImageFile=wizard_light.png
WizardImageFileDynamicDark=wizard_dark.png
WizardSmallImageFile=wizard_small_light.png
WizardSmallImageFileDynamicDark=wizard_small_dark.png
ShowLanguageDialog=auto
AppMutex=Local\cn.yooss.moodiary.desktop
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
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Moodiary"; Filename: "{app}\Moodiary.exe"; AppUserModelID: "cn.yooss.moodiary"
Name: "{autodesktop}\Moodiary"; Filename: "{app}\Moodiary.exe"; AppUserModelID: "cn.yooss.moodiary"; Tasks: desktopicon

[Registry]
; Pre-register AUMID for Windows toasts and remove it cleanly on uninstall.
Root: HKCU; Subkey: "Software\Classes\AppUserModelId\cn.yooss.moodiary"; ValueType: string; ValueName: "DisplayName"; ValueData: "Moodiary"; Flags: uninsdeletekey

[Run]
Filename: "{app}\Moodiary.exe"; Description: "{cm:LaunchProgram,Moodiary}"; Flags: nowait postinstall skipifsilent
