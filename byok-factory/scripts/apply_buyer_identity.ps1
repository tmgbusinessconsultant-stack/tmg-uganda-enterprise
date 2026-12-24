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

# Web identity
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

# Android identity (applicationId + android:label)
$gradleKts = Join-Path $PackageDir "android\app\build.gradle.kts"
if ((Test-Path -LiteralPath $gradleKts) -and -not [string]::IsNullOrWhiteSpace($cfg.bundleId)) {
    $gTxt = [System.IO.File]::ReadAllText($gradleKts, $utf8)
    $gTxt = [regex]::Replace($gTxt, 'applicationId\s*=\s*"[^"]+"', "applicationId = `"$($cfg.bundleId)`"")
    [System.IO.File]::WriteAllText($gradleKts, $gTxt, $utf8)
}
$androidManifest = Join-Path $PackageDir "android\app\src\main\AndroidManifest.xml"
if (Test-Path -LiteralPath $androidManifest) {
    $amTxt = [System.IO.File]::ReadAllText($androidManifest, $utf8)
    $amTxt = [regex]::Replace($amTxt, 'android:label="[^"]+"', "android:label=`"$($cfg.brandName)`"")
    [System.IO.File]::WriteAllText($androidManifest, $amTxt, $utf8)
}

# Windows identity (Runner.rc ProductName & FileDescription)
$runnerRc = Join-Path $PackageDir "windows\runner\Runner.rc"
if (Test-Path -LiteralPath $runnerRc) {
    $rcTxt = [System.IO.File]::ReadAllText($runnerRc, $utf8)
    $rcTxt = [regex]::Replace($rcTxt, '"ProductName",\s*"[^"]+"', "`"ProductName`", `"$($cfg.brandName)`"")
    $rcTxt = [regex]::Replace($rcTxt, '"FileDescription",\s*"[^"]+"', "`"FileDescription`", `"$($cfg.brandName)`"")
    [System.IO.File]::WriteAllText($runnerRc, $rcTxt, $utf8)
}

# Re-seal SHA256SUMS.txt after all approved branding transformations
$sealScript = Join-Path $PSScriptRoot "seal_byok_checksums.ps1"
& $sealScript -PackageDir $PackageDir

Write-Host "Applied cross-platform buyer identity '$($cfg.brandName)' ($($cfg.bundleId)) & re-sealed checksums in $PackageDir" -ForegroundColor Green
