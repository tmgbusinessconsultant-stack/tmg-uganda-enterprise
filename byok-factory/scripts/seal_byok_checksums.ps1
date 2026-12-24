param(
    [Parameter(Mandatory = $true)]
    [string]$PackageDir
)

$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $PackageDir)) { throw "PackageDir not found: $PackageDir" }

$utf8 = [System.Text.UTF8Encoding]::new($false)
$fullDest = (Resolve-Path -LiteralPath $PackageDir).Path
$allForHash = Get-ChildItem -LiteralPath $fullDest -Recurse -File |
    Where-Object { $_.Name -ne "SHA256SUMS.txt" } |
    Sort-Object FullName

$rootPrefix = $fullDest.TrimEnd('\','/') + [System.IO.Path]::DirectorySeparatorChar
$hashLines = New-Object System.Collections.Generic.List[string]
foreach ($hf in $allForHash) {
    $rel = $hf.FullName.Substring($rootPrefix.Length).Replace('\','/')
    $sha = (Get-FileHash -LiteralPath $hf.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
    $hashLines.Add("$sha  $rel")
}
[System.IO.File]::WriteAllText((Join-Path $fullDest "SHA256SUMS.txt"), (($hashLines -join "`n") + "`n"), $utf8)
Write-Host "Sealed $($hashLines.Count) file checksums in $fullDest\SHA256SUMS.txt" -ForegroundColor Green
