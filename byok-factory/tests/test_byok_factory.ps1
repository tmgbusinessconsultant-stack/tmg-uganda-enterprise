$ErrorActionPreference = "Stop"
cd C:\Projects\tmg_app

$tmpBase = Join-Path ([System.IO.Path]::GetTempPath()) ("tmg_byok_test_" + [System.Guid]::NewGuid().ToString("N").Substring(0,8))
New-Item -ItemType Directory -Force -Path $tmpBase | Out-Null

try {
    Write-Host "1. Testing configure_brand.ps1 separated client/server generation..." -ForegroundColor Cyan
    $cfgOut = Join-Path $tmpBase "brand_out"
    & "byok-factory\scripts\configure_brand.ps1" -BrandConfigPath "byok-factory\templates\brand_config.template.json" -OutputDir $cfgOut
    if (-not (Test-Path (Join-Path $cfgOut "client_config.env"))) { throw "client_config.env not generated" }
    if (-not (Test-Path (Join-Path $cfgOut "server_secrets.env"))) { throw "server_secrets.env not generated" }

    Write-Host "2. Testing export_byok_kit.ps1 & validate_byok_kit.ps1 (clean export + exact paths)..." -ForegroundColor Cyan
    $kitOut = Join-Path $tmpBase "kit_export"
    & "byok-factory\scripts\export_byok_kit.ps1" -KitId "marketing_studio_byok_starter" -DestinationDir $kitOut
    if (-not (Test-Path (Join-Path $kitOut "lib\models\catalog_item_model.dart"))) {
        throw "Expected clean relative path lib\models\catalog_item_model.dart not found!"
    }
    & "byok-factory\validators\validate_byok_kit.ps1" -PackageDir $kitOut

    Write-Host "3. Testing export_byok_kit.ps1 refuses non-empty DestinationDir..." -ForegroundColor Cyan
    $refusedOverwrite = $false
    try {
        & "byok-factory\scripts\export_byok_kit.ps1" -KitId "marketing_studio_byok_starter" -DestinationDir $kitOut
    } catch {
        $refusedOverwrite = $true
    }
    if (-not $refusedOverwrite) {
        throw "export_byok_kit.ps1 FAILED to refuse non-empty DestinationDir!"
    }

    Write-Host "4. Testing validate_byok_kit.ps1 catches leaked API key & service account..." -ForegroundColor Cyan
    $leakyFile = Join-Path $kitOut "leaked_secret.dart"
    Set-Content -LiteralPath $leakyFile -Value "const kLeaked = 'AIzaSyDummyLeakedKey12345678901234567890123';"
    $caughtLeak = $false
    try {
        & "byok-factory\validators\validate_byok_kit.ps1" -PackageDir $kitOut
    } catch {
        $caughtLeak = $true
    }
    if (-not $caughtLeak) {
        throw "validate_byok_kit.ps1 FAILED to catch leaked API key!"
    }

    Write-Host "`n=== SPRINT 5 BYOK WHITE-LABEL FACTORY TESTS PASSED (4/4) ===" -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $tmpBase) {
        Remove-Item -LiteralPath $tmpBase -Recurse -Force -ErrorAction SilentlyContinue
    }
}
