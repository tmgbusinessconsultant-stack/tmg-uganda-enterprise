$ErrorActionPreference = "Stop"
Set-Location "C:\Projects\tmg_app"

$cleanDir = Join-Path ([System.IO.Path]::GetTempPath()) ("tmg_byok_cleanroom_" + [System.Guid]::NewGuid().ToString("N").Substring(0,8))
Write-Host "`n=== SPRINT 5B: CLEAN-ROOM BUYER CERTIFICATION ===" -ForegroundColor Cyan
Write-Host "Clean-room directory: $cleanDir"

try {
    # Step 1: Export clean BYOK package
    & "byok-factory\scripts\export_byok_kit.ps1" -KitId "marketing_studio_byok_starter" -DestinationDir $cleanDir

    # Step 2: Run secret & structure validator
    & "byok-factory\validators\validate_byok_kit.ps1" -PackageDir $cleanDir
    & "byok-factory\validators\validate_dart_dependencies.ps1" -PackageDir $cleanDir
    if (-not (Test-Path (Join-Path $cleanDir "lib\byok_main.dart"))) {
        throw "Missing standalone entry point lib/byok_main.dart in exported package!"
    }

    # Step 3: Resolve dependencies offline & run flutter analyze inside clean-room directory
    Push-Location $cleanDir
    try {
        Write-Host "Running flutter pub get --offline in clean-room package..." -ForegroundColor Cyan
        flutter pub get --offline
        if ($LASTEXITCODE -ne 0) { throw "Clean-room flutter pub get failed" }

        Write-Host "Running flutter analyze on standalone BYOK entry point & Marketing Studio..." -ForegroundColor Cyan
        flutter analyze --no-pub
        if ($LASTEXITCODE -ne 0) { throw "Clean-room flutter analyze failed" }

        Write-Host "Running independent clean-room Flutter Web build (-t lib/byok_main.dart)..." -ForegroundColor Cyan
        flutter build web --no-pub -t lib/byok_main.dart `
            --dart-define=APP_BRAND_NAME="Acme Retail Marketing Studio" `
            --dart-define=DEFAULT_CURRENCY_CODE="USD" `
            --dart-define=TMG_FUNCTIONS_BASE_URL="https://example.com"
        if ($LASTEXITCODE -ne 0) { throw "Clean-room independent flutter build web failed" }
    } finally {
        Pop-Location
    }

    Write-Host "`n=== SPRINT 5B CLEAN-ROOM BUYER CERTIFICATION PASSED! ===" -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $cleanDir) {
        Remove-Item -LiteralPath $cleanDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
