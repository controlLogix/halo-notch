; Compile with scripts/windows-installer.ps1 after packaging Halo for Windows.
[Setup]
AppId={{6673D233-1E47-40A1-8721-214A01615ADA}
AppName=Halo
AppVersion={#HaloVersion}
AppPublisher=Halo contributors
AppPublisherURL=https://github.com/controlLogix/halo-notch
AppSupportURL=https://github.com/controlLogix/halo-notch/issues
AppUpdatesURL=https://github.com/controlLogix/halo-notch/releases
DefaultDirName={localappdata}\Programs\Halo
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
SetupIconFile=..\Desktop\assets\Ribbon.ico
UninstallDisplayIcon={app}\Halo.exe
OutputDir=..
OutputBaseFilename=Halo-Windows-x64-Setup
Compression=lzma2/fast
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: unchecked

[Files]
Source: "..\build\desktop\Halo-win32-x64\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{userprograms}\Halo"; Filename: "{app}\Halo.exe"
Name: "{userdesktop}\Halo"; Filename: "{app}\Halo.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\Halo.exe"; Description: "Launch Halo"; Flags: postinstall nowait skipifsilent
