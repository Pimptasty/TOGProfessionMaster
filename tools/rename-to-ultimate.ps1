param([switch]$DryRun)

$ErrorActionPreference = "Stop"
$WowBase = "${env:ProgramFiles(x86)}\World of Warcraft"
$Flavours = @("_classic_era_", "_classic_", "_anniversary_", "_retail_", "_forever_", "_classic_beta_")
$OldName = "TOGProfessionMaster"
$NewName = "UltimateProfessionMaster"
$Source = Join-Path $WowBase "_classic_era_\Interface\AddOns\$OldName"
$Target = Join-Path $WowBase "_classic_era_\Interface\AddOns\$NewName"
$SubmoduleConfig = "C:\Users\ianpl\wow-addon-gitdirs\_classic_era_\$OldName\modules\Tests\wowapi\config"

function Step($text) { Write-Host "  $text" -ForegroundColor Cyan }

if (-not (Test-Path -LiteralPath (Join-Path $Source "UltimateProfessionMaster.toc"))) {
    if (Test-Path -LiteralPath $Target) { Write-Host "Already renamed: $Target" -ForegroundColor Yellow } else { Write-Host "Not found: $Source" -ForegroundColor Red }
    exit 1
}

Write-Host "=== Rename $OldName to $NewName ===" -ForegroundColor Magenta
if ($DryRun) { Write-Host "DRY RUN: nothing is changed." -ForegroundColor Yellow }

$watchers = Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -and $_.CommandLine -match "wow-version-replication" -and $_.CommandLine -match $OldName }
foreach ($w in $watchers) {
    Step "stop sync watcher pid $($w.ProcessId)"
    if (-not $DryRun) { Stop-Process -Id $w.ProcessId -Force }
}

foreach ($ver in $Flavours) {
    if ($ver -eq "_classic_era_") { continue }
    $replica = Join-Path $WowBase "$ver\Interface\AddOns\$OldName"
    if (Test-Path -LiteralPath $replica) {
        Step "remove old dev copy $replica"
        if (-not $DryRun) { Remove-Item -LiteralPath $replica -Recurse -Force }
    }
}

Step "rename $Source -> $Target"
if (-not $DryRun) { Rename-Item -LiteralPath $Source -NewName $NewName }

if (Test-Path -LiteralPath $SubmoduleConfig) {
    Step "point the Tests/wowapi submodule at the new folder"
    if (-not $DryRun) {
        $text = [IO.File]::ReadAllText($SubmoduleConfig)
        $text = $text -replace "/AddOns/$OldName/Tests/wowapi", "/AddOns/$NewName/Tests/wowapi"
        [IO.File]::WriteAllText($SubmoduleConfig, $text)
    }
}

$repo = if ($DryRun) { $Source } else { $Target }
$stub = Join-Path $repo $OldName
foreach ($ver in $Flavours) {
    $addons = Join-Path $WowBase "$ver\Interface\AddOns"
    if (-not (Test-Path -LiteralPath $addons)) { continue }
    $dest = Join-Path $addons $OldName
    Step "install the old-settings folder at $dest"
    if (-not $DryRun) {
        New-Item -ItemType Directory -Path $dest -Force | Out-Null
        Get-ChildItem -LiteralPath $stub -File | Copy-Item -Destination $dest -Force
    }
}

Write-Host ""
Write-Host "Done. Open $Target in VS Code, then start the sync watcher there." -ForegroundColor Green
