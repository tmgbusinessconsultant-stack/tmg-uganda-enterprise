param(
    [Parameter(Mandatory = $true)]
    [string]$PackageDir,

    [Parameter(Mandatory = $true)]
    [string]$BrandConfigPath
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $PackageDir)) { throw "PackageDir not found: $PackageDir" }
if (-not (Test-Path -LiteralPath $BrandConfigPath)) { throw "BrandConfigPath not found: $BrandConfigPath" }

$cfg = Get-Content -LiteralPath $BrandConfigPath -Raw | ConvertFrom-Json
$utf8 = [System.Text.UTF8Encoding]::new($false)

$webIndex = Join-Path $PackageDir "web\index.html"
if (Test-Path -LiteralPath $webIndex) {
    $html = [System.IO.File]::ReadAllText($webIndex, $utf8)
    $html = [regex]::Replace($html, "<title>.*?</title>", "<title>$($cfg.brandName)</title>")
    [System.IO.File]::WriteAllText($webIndex, $html, $utf8)
}

$webManifest = Join-Path $PackageDir "web\manifest.json"
if (Test-Path -LiteralPath $webManifest) {
    $mf = Get-Content -LiteralPath $webManifest -Raw | ConvertFrom-Json
    $mf.name = $cfg.brandName
    $mf.short_name = $cfg.brandName
    if (-not [string]::IsNullOrWhiteSpace($cfg.primaryHex)) {
        $mf.theme_color = $cfg.primaryHex
    }
    [System.IO.File]::WriteAllText($webManifest, ($mf | ConvertTo-Json -Depth 5), $utf8)
}

Write-Host "Applied buyer platform identity '$($cfg.brandName)' to $PackageDir" -ForegroundColor Green
