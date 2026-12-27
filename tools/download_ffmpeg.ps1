# Downloads FFmpeg Essentials and puts ffmpeg.exe in tools\ for bundling.
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$tools = Join-Path $root "tools"
New-Item -ItemType Directory -Force $tools | Out-Null
$zip = Join-Path $env:TEMP "ffmpeg-essentials.zip"
Invoke-WebRequest "https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip" -OutFile $zip
$extract = Join-Path $env:TEMP "ffmpeg-essentials"
if (Test-Path $extract) { Remove-Item $extract -Recurse -Force }
Expand-Archive $zip $extract
$exe = Get-ChildItem $extract -Recurse -Filter "ffmpeg.exe" | Select-Object -First 1
Copy-Item $exe.FullName (Join-Path $tools "ffmpeg.exe") -Force
$license = Get-ChildItem $extract -Recurse -Filter "LICENSE*" | Select-Object -First 1
if ($license) { Copy-Item $license.FullName (Join-Path $tools "FFMPEG_LICENSE.txt") -Force }
Write-Host "FFmpeg bundled: $tools\ffmpeg.exe"
& (Join-Path $tools "ffmpeg.exe") -version | Select-Object -First 1
