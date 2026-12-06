param(
[Parameter(Mandatory=$true)][string]$StationJsonPath
)
$ErrorActionPreference = "Stop"
$studioRoot = Split-Path -Parent $PSScriptRoot
Set-Location $studioRoot
Copy-Item $StationJsonPath "$PSScriptRoot\station.json" -Force
$cfg = Get-Content "$PSScriptRoot\station.json" -Raw | ConvertFrom-Json
$slug = ($cfg.stationName -replace '[^A-Za-z0-9]+', '').Trim('')
if (-not $slug) { $slug = $cfg.stationId }
flutter build windows --release
$iscc = @("$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe", "C:\Program Files\Inno Setup 6\ISCC.exe", "C:\Program Files (x86)\Inno Setup 6\ISCC.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $iscc) { throw "Inno Setup 6 (ISCC.exe) not found." }
& $iscc "/DStationSlug=$slug" "$PSScriptRoot\device_studio_setup.iss"
Write-Host "Built bound station installer: $studioRoot\build\installer\TMG_Device_Studio_$slug.exe" -ForegroundColor Green

