$ErrorActionPreference = "Stop"
Set-Location "C:\Projects\tmg_app"

$tmpRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("tmg_zip_cert_" + [System.Guid]::NewGuid().ToString("N").Substring(0,8))
$releaseOut = Join-Path $tmpRoot "release"
$extractDir = Join-Path $tmpRoot "buyer_extracted"

Write-Host "`n=== SPRINT 5G: COMMERCIAL ZIP EXTRACTION & INDEPENDENT BUILD CERTIFICATION ===" -ForegroundColor Cyan
try {
    & "byok-factory\scripts\build_release_zip.ps1" `
        -KitId "marketing_studio_byok_starter" `
        -ReleaseVersion "1.0.0" `
        -BrandConfigPath "byok-factory\templates\brand_config.template.json" `
        -OutputDir $releaseOut

    $manifest = Get-Content -LiteralPath (Join-Path $releaseOut "RELEASE_MANIFEST.json") -Raw | ConvertFrom-Json
    $zipFile = Join-Path $releaseOut $manifest.archiveFileName
    $shaFile = "$zipFile.sha256"

    if (-not (Test-Path -LiteralPath $zipFile)) { throw "Missing commercial ZIP archive" }
    if (-not (Test-Path -LiteralPath $shaFile)) { throw "Missing .sha256 checksum file" }

    $recordedLine = (Get-Content -LiteralPath $shaFile -Raw).Trim()
    $computedHash = (Get-FileHash -LiteralPath $zipFile -Algorithm SHA256).Hash.ToLowerInvariant()
    if (-not $recordedLine.StartsWith($computedHash)) {
        throw "ZIP .sha256 sidecar mismatch!"
    }

    New-Item -ItemType Directory -Force -Path $extractDir | Out-Null
    Expand-Archive -LiteralPath $zipFile -DestinationPath $extractDir -Force

    & "byok-factory\validators\validate_byok_kit.ps1" -PackageDir $extractDir
    & "byok-factory\validators\validate_dart_dependencies.ps1" -PackageDir $extractDir

    Push-Location $extractDir
    try {
        flutter pub get --offline
        if ($LASTEXITCODE -ne 0) { throw "Extracted ZIP flutter pub get failed" }

        flutter analyze --no-pub
        if ($LASTEXITCODE -ne 0) { throw "Extracted ZIP flutter analyze failed" }

        flutter build web --no-pub -t lib/byok_main.dart `
            --dart-define=APP_BRAND_NAME="Acme Retail Group" `
            --dart-define=DEFAULT_CURRENCY_CODE="USD" `
            --dart-define=TMG_FUNCTIONS_BASE_URL="https://example.com"
        if ($LASTEXITCODE -ne 0) { throw "Extracted ZIP flutter build web failed" }
    } finally {
        Pop-Location
    }

    Write-Host "`n=== SPRINT 5G ZIP EXTRACTION & INDEPENDENT BUILD CERTIFICATION PASSED! ===" -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $tmpRoot) {
        Remove-Item -LiteralPath $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
