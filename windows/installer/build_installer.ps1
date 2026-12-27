$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..\..")

$releaseDir = "build\windows\x64\runner\Release"
if (-not (Test-Path "$releaseDir\tmg_app.exe")) {
    throw "Release build missing. Run: flutter build windows --release"
}

# Find real ffmpeg.exe, WinGet Links entry is a 0-byte alias
$ffmpegCandidates = @()
$wingetPackages = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
if (Test-Path $wingetPackages) {
    $ffmpegCandidates += Get-ChildItem $wingetPackages -Recurse -Filter "ffmpeg.exe" -ErrorAction SilentlyContinue |
        Where-Object { $_.Length -gt 1000000 }
}
$pathFfmpeg = Get-Command ffmpeg -ErrorAction SilentlyContinue
if ($pathFfmpeg -and (Get-Item $pathFfmpeg.Source).Length -gt 1000000) {
    $ffmpegCandidates += Get-Item $pathFfmpeg.Source
}
if (-not $ffmpegCandidates) {
    throw "Real ffmpeg.exe not found. Install: winget install --id Gyan.FFmpeg -e"
}
$ffmpeg = $ffmpegCandidates | Sort-Object Length -Descending | Select-Object -First 1
Write-Host "FFmpeg source: $($ffmpeg.FullName) ($($ffmpeg.Length) bytes)"

$toolsDir = Join-Path $releaseDir "tools"
New-Item -ItemType Directory -Path $toolsDir -Force | Out-Null
Copy-Item $ffmpeg.FullName (Join-Path $toolsDir "ffmpeg.exe") -Force

# Copy license if present beside real binary
$license = Get-ChildItem (Split-Path $ffmpeg.DirectoryName -Parent) -Recurse -Include "LICENSE*","COPYING*" -ErrorAction SilentlyContinue |
    Select-Object -First 1
if ($license) {
    Copy-Item $license.FullName (Join-Path $toolsDir "FFMPEG-LICENSE.txt") -Force
    Write-Host "FFmpeg license copied: $($license.FullName)"
} else {
    Write-Host "WARNING: FFmpeg license file not found beside binary" -ForegroundColor Yellow
}

Write-Host "`n=== BUNDLED FFMPEG VERIFY ===" -ForegroundColor Cyan
& (Join-Path $toolsDir "ffmpeg.exe") -version | Select-Object -First 1
if ($LASTEXITCODE -ne 0) { throw "Bundled ffmpeg.exe failed to run" }
Get-ChildItem $toolsDir | Select-Object Name, Length

Write-Host "`n=== INNO SETUP ===" -ForegroundColor Cyan
$iscc = Get-Command ISCC.exe -ErrorAction SilentlyContinue
if (-not $iscc) {
    $isccPath = @(
        "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
        "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
        "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($isccPath) { $iscc = Get-Item $isccPath }
}
if ($iscc) {
    $isccExe = if ($iscc.Source) { $iscc.Source } else { $iscc.FullName }
    Write-Host "ISCC: $isccExe"
    & $isccExe "windows\installer\tmg_setup.iss"
    if ($LASTEXITCODE -ne 0) { throw "Inno Setup compile failed" }
    Get-ChildItem "build\installer" | Select-Object Name, Length, LastWriteTime
} else {
    Write-Host "ISCC.exe not found. Install Inno Setup 6, then rerun this script." -ForegroundColor Yellow
    Write-Host "FFmpeg is bundled in Release\tools and ready for installer compile."
}
