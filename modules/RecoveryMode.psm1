function Start-RecoveryMode {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory=$true)]
        [string]$RootPath,

        [Parameter(Mandatory=$false)]
        [string]$DestinationPath = "Recovered",

        [Parameter(Mandatory=$false)]
        $CategoriesConfig,

        [switch]$DryRun,

        [switch]$ConfirmAction
    )

    $stats = [PSCustomObject]@{
        Processed = 0
        Moved = 0
        Errors = 0
    }

    if (-not (Test-Path $RootPath)) {
        return $stats
    }

    $resolvedRoot = (Resolve-Path $RootPath -ErrorAction Stop).Path
    
    if ([System.IO.Path]::IsPathRooted($DestinationPath)) {
        $recoveredDest = $DestinationPath
    } else {
        $recoveredDest = Join-Path -Path $resolvedRoot -ChildPath $DestinationPath
    }

    if (-not (Test-Path $recoveredDest)) {
        if (-not $DryRun) {
            try {
                New-Item -ItemType Directory -Path $recoveredDest -Force -ErrorAction Stop | Out-Null
            } catch {
                $stats.Errors++
                return $stats
            }
        }
    }

    $Categories = @{}
    if ($null -ne $CategoriesConfig) {
        foreach ($prop in $CategoriesConfig.PSObject.Properties) {
            $Categories[$prop.Name] = $prop.Value
        }
    } else {
        $Categories = @{
            "Images"    = @('.jpg', '.jpeg', '.png', '.gif', '.bmp', '.tiff', '.webp', '.svg')
            "Videos"    = @('.mp4', '.avi', '.mkv', '.mov', '.wmv', '.flv', '.webm')
            "Documents" = @('.doc', '.docx', '.pdf', '.txt', '.rtf', '.xls', '.xlsx', '.ppt', '.pptx', '.csv')
            "Code"      = @('.ps1', '.psm1', '.js', '.ts', '.html', '.css', '.json', '.md', '.py', '.java', '.c', '.cpp', '.cs', '.go', '.rs')
        }
    }

    $SystemFolders = @(
        'Windows', 'Program Files', 'Program Files (x86)', 'ProgramData',
        '$RECYCLE.BIN', 'System Volume Information', 'Recovery',
        'PerfLogs', 'Boot', 'EFI', 'SmartDiskCleaner', 'Config.Msi'
    )
    
    $SystemFilePatterns = @('pagefile\.sys$', 'hiberfil\.sys$', 'swapfile\.sys$', 'dumpstack\.log$', 'bootmgr$')

    [array]$items = Get-ChildItem -Path $resolvedRoot -Force -ErrorAction SilentlyContinue

    foreach ($item in $items) {
        $stats.Processed++

        $resolvedRecoveredDest = ""
        if (-not $DryRun) {
            $resolvedRecoveredDest = (Resolve-Path $recoveredDest -ErrorAction SilentlyContinue).Path
        } else {
            $resolvedRecoveredDest = $recoveredDest
        }

        if ($item.FullName -eq $resolvedRecoveredDest) { continue }

        if ($item.PSIsContainer) {
            if ($SystemFolders -contains $item.Name) { continue }
        } else {
            $skipFile = $false
            foreach ($pattern in $SystemFilePatterns) {
                if ($item.Name -match $pattern) { $skipFile = $true; break }
            }
            if ($skipFile) { continue }
        }

        $targetCategory = "Others"
        if ($item.PSIsContainer) {
            $targetCategory = "Projects"
        } else {
            $ext = $item.Extension.ToLowerInvariant()
            foreach ($category in $Categories.Keys) {
                if ($Categories[$category] -contains $ext) {
                    $targetCategory = $category
                    break
                }
            }
        }

        $targetDir = Join-Path -Path $recoveredDest -ChildPath $targetCategory
        $destinationPathTarget = Join-Path -Path $targetDir -ChildPath $item.Name

        if ($DryRun) {
            Write-Host "[DRY-RUN] Would move: $($item.FullName)" -ForegroundColor Cyan
            $stats.Moved++
        } else {
            if (-not (Test-Path $targetDir)) {
                try {
                    New-Item -ItemType Directory -Path $targetDir -Force -ErrorAction Stop | Out-Null
                } catch {
                    $stats.Errors++
                }
            }

            if (-not (Test-Path $destinationPathTarget)) {
                try {
                    Move-Item -Path $item.FullName -Destination $targetDir -Force -ErrorAction Stop
                    $stats.Moved++
                    if (Get-Command Write-Log -ErrorAction SilentlyContinue) {
                        Write-Log -Message "Moved: $($item.Name) → $targetCategory"
                    }
                } catch {
                    $stats.Errors++
                }
            }
        }
    }

    return $stats
}
Export-ModuleMember -Function Start-RecoveryMode
