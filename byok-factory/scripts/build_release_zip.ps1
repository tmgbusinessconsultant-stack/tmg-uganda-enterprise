param(
    [Parameter(Mandatory = $false)]
    [string]$KitId = "marketing_studio_byok_starter",

    [Parameter(Mandatory = $false)]
    [string]$ReleaseVersion = "1.0.0",

    [Parameter(Mandatory = $false)]
    [string]$BrandConfigPath = "",

    [Parameter(Mandatory = $true)]
    [string]$OutputDir,

    [switch]$AllowDirtySource
)

$ErrorActionPreference = "Stop"
if ([string]::IsNullOrWhiteSpace($OutputDir)) {
    throw "OutputDir is required."
}

$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..\..")).Path
$fullOut = [System.IO.Path]::GetFullPath($OutputDir)
if ($fullOut.Equals($repoRoot, [System.StringComparison]::OrdinalIgnoreCase) -or
    $fullOut.StartsWith($repoRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw "Unsafe OutputDir: must be outside source repository ($repoRoot)."
}

if (Test-Path -LiteralPath $fullOut) {
    $items = Get-ChildItem -LiteralPath $fullOut -Force -ErrorAction SilentlyContinue
    if ($null -ne $items -and $items.Count -gt 0) {
        throw "Refusing to overwrite non-empty OutputDir: $fullOut"
    }
} else {
    New-Item -ItemType Directory -Force -Path $fullOut | Out-Null
}

if (-not $AllowDirtySource) {
    $dirtyTracked = git -C $repoRoot status --porcelain --untracked-files=no
    if (-not [string]::IsNullOrWhiteSpace(($dirtyTracked -join ""))) {
        throw "Refusing to package release from dirty Git working tree. Commit tracked changes first or pass -AllowDirtySource for local testing."
    }
}
$commitSha = (git -C $repoRoot rev-parse --short HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($commitSha)) {
    throw "Unable to resolve source Git commit SHA."
}

$stagingDir = Join-Path $fullOut "package_staging"
$exportScript = Join-Path $PSScriptRoot "export_byok_kit.ps1"
$brandScript = Join-Path $PSScriptRoot "apply_buyer_identity.ps1"
$kitValidator = Join-Path $repoRoot "byok-factory\validators\validate_byok_kit.ps1"
$depValidator = Join-Path $repoRoot "byok-factory\validators\validate_dart_dependencies.ps1"

# 1. Export clean BYOK kit
& $exportScript -KitId $KitId -SourceRoot $repoRoot -DestinationDir $stagingDir
if ($LASTEXITCODE -ne 0) { throw "BYOK kit export failed." }

# 2. Apply optional buyer branding (which automatically re-seals SHA256SUMS.txt)
$brandLabel = "unbranded_starter"
if (-not [string]::IsNullOrWhiteSpace($BrandConfigPath)) {
    $cfg = Get-Content -LiteralPath $BrandConfigPath -Raw | ConvertFrom-Json
    $brandLabel = ($cfg.bundleId -replace '[^a-zA-Z0-9._-]', '_')
    & $brandScript -PackageDir $stagingDir -BrandConfigPath $BrandConfigPath
    if ($LASTEXITCODE -ne 0) { throw "Buyer identity transformation failed." }
}

# 3. Fail-closed security, checksum bijection & Dart import closure validation
& $kitValidator -PackageDir $stagingDir
if ($LASTEXITCODE -ne 0) { throw "BYOK security/checksum validation failed." }

& $depValidator -PackageDir $stagingDir
if ($LASTEXITCODE -ne 0) { throw "Dart dependency closure validation failed." }

# 4. Build downloadable commercial ZIP + ZIP SHA-256 + RELEASE_MANIFEST.json
$zipFileName = "TMG-AI-Marketing-Studio-BYOK-v$ReleaseVersion-$brandLabel.zip"
$zipPath = Join-Path $fullOut $zipFileName
Compress-Archive -Path (Join-Path $stagingDir "*") -DestinationPath $zipPath -CompressionLevel Optimal

$zipSha256 = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
$utf8 = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText("$zipPath.sha256", "$zipSha256  $zipFileName`n", $utf8)

$sbom = Get-Content -LiteralPath (Join-Path $stagingDir "SBOM.json") -Raw | ConvertFrom-Json
$releaseManifest = [ordered]@{
    product = "TMG AI Marketing Studio (BYOK Starter Kit)"
    kitId = $KitId
    releaseVersion = $ReleaseVersion
    sourceCommit = $commitSha
    builtAtUtc = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    brandingProfile = $brandLabel
    archiveFileName = $zipFileName
    archiveSha256 = $zipSha256
    archiveBytes = (Get-Item -LiteralPath $zipPath).Length
    sbomFormat = "$($sbom.bomFormat) $($sbom.specVersion)"
    sbomComponentCount = $sbom.components.Count
    validationStatus = "PASSED_ZERO_SECRETS_AND_1TO1_CHECKSUMS"
}
[System.IO.File]::WriteAllText((Join-Path $fullOut "RELEASE_MANIFEST.json"), ($releaseManifest | ConvertTo-Json -Depth 5), $utf8)

# Remove uncompressed staging folder so OutputDir contains strictly the certified deliverable artifacts
Remove-Item -LiteralPath $stagingDir -Recurse -Force

Write-Host "`n=== CERTIFIED COMMERCIAL BYOK RELEASE BUNDLE READY ===" -ForegroundColor Green
Write-Host "Archive : $zipPath"
Write-Host "SHA-256 : $zipSha256"
Write-Host "Commit  : $commitSha"
