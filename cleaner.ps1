[CmdletBinding()]
param(
    [string]$TargetDir,
    [string]$Mode = "",
    [switch]$DryRun,
    [switch]$Confirm
)

function Show-Help {
    Write-Host "SmartDiskCleaner CLI" -ForegroundColor Cyan
    Write-Host "===================="
    Write-Host "Usage: .\cleaner.ps1 -Mode <organize|recover|duplicates> [-TargetDir <path>] [-DryRun] [-Confirm]"
}

$PSScriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Definition
Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath "modules\Logger.psm1") -Force
Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath "modules\FileOrganizer.psm1") -Force
Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath "modules\RecoveryMode.psm1") -Force
Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath "modules\Deduplicator.psm1") -Force

$configPath = Join-Path -Path $PSScriptRoot -ChildPath "config.json"
$config = $null
if (Test-Path $configPath) {
    try {
        $config = Get-Content $configPath -Raw | ConvertFrom-Json
    } catch {}
}

if ([string]::IsNullOrWhiteSpace($TargetDir)) {
    if ($null -ne $config -and -not [string]::IsNullOrWhiteSpace($config.source)) {
        $TargetDir = $config.source
    } else {
        $TargetDir = $PWD
    }
}

$resolvedTarget = (Resolve-Path $TargetDir -ErrorAction SilentlyContinue).Path
if (-not $resolvedTarget) {
    Write-Warning "Target directory does not exist: $TargetDir"
    exit
}

if ($resolvedTarget -match "(?i)^c:\\?$") {
    Write-Warning "Safety block: Cannot run against C:\ root directly."
    exit
}
if ($resolvedTarget -match "(?i)^c:\\windows") {
    Write-Warning "Safety block: Target directory cannot be C:\Windows."
    exit
}

$destFolderName = "Organized"
if ($Mode -eq 'recover') { $destFolderName = "Recovered" }
if ($null -ne $config -and -not [string]::IsNullOrWhiteSpace($config.destination)) {
    $destFolderName = $config.destination
}

if ([System.IO.Path]::IsPathRooted($destFolderName)) {
    $resolvedDest = $destFolderName
} else {
    $resolvedDest = Join-Path -Path $resolvedTarget -ChildPath $destFolderName
}

if ($Mode -in @("recover", "duplicates") -and -not $Confirm -and -not $DryRun) {
    Write-Host "Use -Confirm to proceed"
    exit
}

$commonArgs = @{}
if ($DryRun) { $commonArgs.DryRun = $true }
if ($null -ne $config -and $null -ne $config.categories) {
    $commonArgs.CategoriesConfig = $config.categories
}

$statistics = $null
$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

switch ($Mode) {
    'organize' {
        Write-Host "Mode: Organize"
        $statistics = Organize-Files -SourcePath $resolvedTarget -DestinationPath $resolvedDest @commonArgs
    }
    'recover' {
        Write-Host "Mode: Recover"
        $recoveryArgs = $commonArgs.Clone()
        $recoveryArgs.ConfirmAction = $Confirm
        $statistics = Start-RecoveryMode -RootPath $resolvedTarget -DestinationPath $resolvedDest @recoveryArgs
    }
    'duplicates' {
        Write-Host "Mode: Duplicates"
        $dedupeArgs = @{}
        if ($DryRun) { $dedupeArgs.DryRun = $true }
        $dedupeArgs.ConfirmAction = $Confirm
        $statistics = Remove-DuplicateImages -TargetDirectory $resolvedDest @dedupeArgs
    }
    default {
        Write-Warning "Invalid mode provided."
        Show-Help
        exit
    }
}

$stopwatch.Stop()
$elapsed = [math]::Round($stopwatch.Elapsed.TotalSeconds, 2)

$processed = 0; $moved = 0; $errors = 0
if ($null -ne $statistics) {
    if ($null -ne $statistics.Processed) { $processed = $statistics.Processed }
    if ($null -ne $statistics.Errors) { $errors = $statistics.Errors }
    if ($null -ne $statistics.Moved) { $moved = $statistics.Moved }
    if ($null -ne $statistics.Deleted) { $moved += $statistics.Deleted }
}

Write-Host "`n--- Summary ---"
Write-Host "Files processed: $processed"
Write-Host "Files moved: $moved"
Write-Host "Errors: $errors"
Write-Host "Time: $elapsed sec"
