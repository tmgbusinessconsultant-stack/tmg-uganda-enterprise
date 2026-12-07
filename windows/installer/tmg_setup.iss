; TMG Enterprise 1-Click Windows Desktop Installer (Inno Setup)
#define MyAppName "TMG Enterprise"
#define MyAppVersion "5.3.0"
#define MyAppPublisher "TMG Business Consulting"
#define MyAppURL "https://tmgbusinessconsulting.com"
#define MyAppExeName "tmg_app.exe"

[Setup]
AppId={{8F4A92C1-4E7B-4B9E-9A3D-530TMGENTERPRISE}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
DefaultDirName={autopf}\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableWelcomePage=yes
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
DisableFinishedPage=yes
OutputDir=..\..\build\installer
OutputBaseFilename=TMG-Enterprise-Windows-Setup
Compression=lzma2/ultra64
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=lowest

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "{cm:LaunchProgram,{#StringChange(MyAppName, '&', '&&')}}"; Flags: nowait postinstall

[Code]
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
begin
  Exec('taskkill.exe', '/F /IM tmg_app.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Result := '';
end;
