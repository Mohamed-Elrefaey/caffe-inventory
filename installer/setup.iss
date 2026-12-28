#define MyAppName      "Caffe Pellini"
#define MyAppVersion   "1.0.0"
#define MyAppPublisher "Mohamed Elrefaey"
#define MyAppExeName   "coffee_inventory.exe"
#define MyAppRelease   "..\build\windows\x64\runner\Release"

[Setup]
AppId={{B2F4A391-7C3E-4D5A-9F1E-8C2D6B3A0E47}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\CaffePellini
DefaultGroupName={#MyAppName}
OutputDir=.
OutputBaseFilename=CaffeStock_Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#MyAppExeName}
UninstallDisplayName={#MyAppName}
Compression=lzma2/ultra64
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
ArchitecturesAllowed=x64compatible
PrivilegesRequired=lowest
WizardStyle=modern
WizardSizePercent=110
MinVersion=10.0.17763
CloseApplications=yes
AppCopyright=Copyright (C) 2025 {#MyAppPublisher}
VersionInfoVersion={#MyAppVersion}
VersionInfoDescription={#MyAppName} Setup
VersionInfoProductName={#MyAppName}
VersionInfoProductVersion={#MyAppVersion}

[Languages]
Name: "arabic";  MessagesFile: "compiler:Languages\Arabic.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "انشاء ايقونة على سطح المكتب"; GroupDescription: "ايقونات اضافية:"
Name: "startupicon"; Description: "تشغيل البرنامج مع بدء Windows"; GroupDescription: "ايقونات اضافية:"; Flags: unchecked

[Files]
; ── الملف الرئيسي ─────────────────────────────────────────────────────────────
Source: "{#MyAppRelease}\{#MyAppExeName}";                 DestDir: "{app}"; Flags: ignoreversion

; ── Flutter runtime ───────────────────────────────────────────────────────────
Source: "{#MyAppRelease}\flutter_windows.dll";             DestDir: "{app}"; Flags: ignoreversion
Source: "{#MyAppRelease}\dartjni.dll";                     DestDir: "{app}"; Flags: ignoreversion

; ── Visual C++ Runtime DLLs (منسوخة من System32 جنب الـ exe) ─────────────────
Source: "{#MyAppRelease}\msvcp140.dll";                    DestDir: "{app}"; Flags: ignoreversion
Source: "{#MyAppRelease}\vcruntime140.dll";                DestDir: "{app}"; Flags: ignoreversion
Source: "{#MyAppRelease}\vcruntime140_1.dll";              DestDir: "{app}"; Flags: ignoreversion

; ── SQLite ────────────────────────────────────────────────────────────────────
Source: "{#MyAppRelease}\sqlite3.dll";                     DestDir: "{app}"; Flags: ignoreversion
Source: "{#MyAppRelease}\sqlite3_flutter_libs_plugin.dll"; DestDir: "{app}"; Flags: ignoreversion

; ── File selector plugin ─────────────────────────────────────────────────────
Source: "{#MyAppRelease}\file_selector_windows_plugin.dll"; DestDir: "{app}"; Flags: ignoreversion

; ── native assets + Flutter data ─────────────────────────────────────────────
Source: "{#MyAppRelease}\native_assets.json";              DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist
Source: "{#MyAppRelease}\data\*"; DestDir: "{app}\data";   Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}";                        Filename: "{app}\{#MyAppExeName}"
Name: "{group}\{cm:UninstallProgram,{#MyAppName}}";  Filename: "{uninstallexe}"
Name: "{autodesktop}\{#MyAppName}";                  Filename: "{app}\{#MyAppExeName}"; Tasks: desktopicon
Name: "{userstartup}\{#MyAppName}";                  Filename: "{app}\{#MyAppExeName}"; Tasks: startupicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "تشغيل {#MyAppName} الان"; Flags: nowait postinstall skipifsilent

[UninstallDelete]
Type: dirifempty; Name: "{app}"
