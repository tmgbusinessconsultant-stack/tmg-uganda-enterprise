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

    Write-Host "2. Testing export_byok_kit.ps1, CycloneDX 1.5 SBOM & validate_byok_kit.ps1..." -ForegroundColor Cyan
    $kitOut = Join-Path $tmpBase "kit_export"
    & "byok-factory\scripts\export_byok_kit.ps1" -KitId "marketing_studio_byok_starter" -DestinationDir $kitOut
    if (-not (Test-Path (Join-Path $kitOut "lib\models\catalog_item_model.dart"))) {
        throw "Expected clean relative path lib\models\catalog_item_model.dart not found!"
    }
    $sbom = Get-Content -LiteralPath (Join-Path $kitOut "SBOM.json") -Raw | ConvertFrom-Json
    if ($sbom.bomFormat -ne "CycloneDX" -or $sbom.specVersion -ne "1.5" -or $sbom.components.Count -lt 10) {
        throw "CycloneDX 1.5 SBOM missing resolved dependency components!"
    }
    & "byok-factory\validators\validate_byok_kit.ps1" -PackageDir $kitOut

    Write-Host "3. Testing apply_buyer_identity.ps1 updates web title & manifest..." -ForegroundColor Cyan
    $brandCopy = Join-Path $tmpBase "kit_branded"
    Copy-Item -LiteralPath $kitOut -Destination $brandCopy -Recurse -Force
    & "byok-factory\scripts\apply_buyer_identity.ps1" -PackageDir $brandCopy -BrandConfigPath "byok-factory\templates\brand_config.template.json"
    $indexHtml = Get-Content -LiteralPath (Join-Path $brandCopy "web\index.html") -Raw
    if ($indexHtml -notmatch "<title>Acme Retail Group</title>") {
        throw "apply_buyer_identity.ps1 did not update web/index.html title!"
    }
    $gradleOut = Get-Content -LiteralPath (Join-Path $brandCopy "android\app\build.gradle.kts") -Raw
    if ($gradleOut -notmatch 'applicationId = "com\.acmeretail\.marketingstudio"') {
        throw "apply_buyer_identity.ps1 did not update Android applicationId!"
    }
    & "byok-factory\validators\validate_byok_kit.ps1" -PackageDir $brandCopy

    Write-Host "4. Testing export_byok_kit.ps1 refuses non-empty DestinationDir..." -ForegroundColor Cyan
    $refusedOverwrite = $false
    try {
        & "byok-factory\scripts\export_byok_kit.ps1" -KitId "marketing_studio_byok_starter" -DestinationDir $kitOut
    } catch {
        $refusedOverwrite = $true
    }
    if (-not $refusedOverwrite) {
        throw "export_byok_kit.ps1 FAILED to refuse non-empty DestinationDir!"
    }

    Write-Host "5. Testing validate_byok_kit.ps1 rejects unlisted file tamper & leaked API key..." -ForegroundColor Cyan
    $tamperFile = Join-Path $kitOut "unlisted_tamper.txt"
    Set-Content -LiteralPath $tamperFile -Value "unauthorized file injection"
    $caughtTamper = $false
    try {
        & "byok-factory\validators\validate_byok_kit.ps1" -PackageDir $kitOut
    } catch {
        $caughtTamper = $true
    }
    if (-not $caughtTamper) {
        throw "validate_byok_kit.ps1 FAILED to reject unlisted file tamper!"
    }
    Remove-Item -LiteralPath $tamperFile -Force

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

    Write-Host "6. Testing build_release_zip.ps1 produces certified ZIP, .sha256 & RELEASE_MANIFEST.json..." -ForegroundColor Cyan
    $relOut = Join-Path $tmpBase "release_bundle"
    & "byok-factory\scripts\build_release_zip.ps1" `
        -KitId "marketing_studio_byok_starter" `
        -ReleaseVersion "1.0.0" `
        -BrandConfigPath "byok-factory\templates\brand_config.template.json" `
        -OutputDir $relOut -AllowDirtySource
    $relManifest = Get-Content -LiteralPath (Join-Path $relOut "RELEASE_MANIFEST.json") -Raw | ConvertFrom-Json
    $zipTarget = Join-Path $relOut $relManifest.archiveFileName
    if (-not (Test-Path -LiteralPath $zipTarget)) { throw "Release ZIP not created!" }
    $actualZipHash = (Get-FileHash -LiteralPath $zipTarget -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualZipHash -ne $relManifest.archiveSha256) { throw "Release ZIP SHA-256 mismatch!" }

    Write-Host "`n=== SPRINT 5F BYOK WHITE-LABEL FACTORY TESTS PASSED (6/6) ===" -ForegroundColor Green
} finally {
    if (Test-Path -LiteralPath $tmpBase) {
        Remove-Item -LiteralPath $tmpBase -Recurse -Force -ErrorAction SilentlyContinue
    }
}
