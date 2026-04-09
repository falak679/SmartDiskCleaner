function Remove-DuplicateImages {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory=$true)]
        [string]$TargetDirectory,

        [switch]$DryRun,

        [switch]$ConfirmAction
    )

    $stats = [PSCustomObject]@{
        Processed = 0
        Deleted = 0
        Errors = 0
    }

    $imagesDir = Join-Path -Path $TargetDirectory -ChildPath "Images"
    if (-not (Test-Path $imagesDir)) {
        return $stats
    }

    [array]$files = Get-ChildItem -Path $imagesDir -File -ErrorAction SilentlyContinue
    $hashes = @{}

    foreach ($file in $files) {
        $stats.Processed++

        $hash = (Get-FileHash -Path $file.FullName -Algorithm MD5 -ErrorAction SilentlyContinue).Hash
        if (-not $hash) { continue }

        if ($hashes.ContainsKey($hash)) {
            $original = $hashes[$hash]
            
            if ($DryRun) {
                Write-Host "[DRY-RUN] Would remove: $($file.FullName)" -ForegroundColor Cyan
                $stats.Deleted++
            } else {
                try {
                    Remove-Item -Path $file.FullName -Force -ErrorAction Stop
                    $stats.Deleted++
                    if (Get-Command Write-Log -ErrorAction SilentlyContinue) {
                        Write-Log -Message "Deleted: $($file.Name) (Matched: $($original.Name))"
                    }
                } catch {
                    $stats.Errors++
                }
            }
        } else {
            $hashes[$hash] = $file
        }
    }

    return $stats
}
Export-ModuleMember -Function Remove-DuplicateImages
