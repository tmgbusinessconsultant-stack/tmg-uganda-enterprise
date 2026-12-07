; TMG Device Studio Bound Station Installer (Inno Setup)
#ifndef StationSlug
  #define StationSlug "Default_Station"
#endif

[Setup]
AppId=TMG_Device_Studio_Enterprise_V1
AppName=TMG Device Studio ({#StationSlug})
AppVersion=1.0.0
AppPublisher=TMG Business Consulting
DefaultDirName={autopf}\TMG Device Studio
DefaultGroupName=TMG Device Studio
OutputDir=..\build\installer
OutputBaseFilename=TMG_Device_Studio_{#StationSlug}
Compression=lzma2/ultra64
SolidCompression=yes
PrivilegesRequired=lowest

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "station.json"; DestDir: "{app}"; Flags: ignoreversion
Source: "platform-tools\*"; DestDir: "{app}\platform-tools"; Flags: ignoreversion recursesubdirs createallsubdirs skipifsourcedoesntexist

[Icons]
Name: "{group}\TMG Device Studio"; Filename: "{app}\tmg_device_studio.exe"
Name: "{autodesktop}\TMG Device Studio"; Filename: "{app}\tmg_device_studio.exe"

[Run]
Filename: "{app}\tmg_device_studio.exe"; Description: "Launch TMG Device Studio"; Flags: nowait postinstall skipifsilent

[Code]

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ResultCode: Integer;
begin
  Exec('taskkill.exe', '/F /IM tmg_device_studio.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Exec('taskkill.exe', '/F /IM adb.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  Result := '';
end;
