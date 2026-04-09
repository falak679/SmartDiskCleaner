function Organize-Files {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory=$true)]
        [string]$SourcePath,

        [Parameter(Mandatory=$true)]
        [string]$DestinationPath,
        
        [Parameter(Mandatory=$false)]
        $CategoriesConfig,

        [switch]$DryRun
    )

    $stats = [PSCustomObject]@{
        Processed = 0
        Moved = 0
        Errors = 0
    }

    if (-not (Test-Path $SourcePath)) {
        return $stats
    }
    
    $resolvedSource = (Resolve-Path $SourcePath -ErrorAction Stop).Path

    if (-not (Test-Path $DestinationPath)) {
        if (-not $DryRun) {
            try {
                New-Item -ItemType Directory -Path $DestinationPath -Force -ErrorAction Stop | Out-Null
            } catch {
                $stats.Errors++
                return $stats
            }
        }
    }
    
    $resolvedDest = ""
    if ($DryRun -and -not (Test-Path $DestinationPath)) {
        $resolvedDest = $DestinationPath
    } else {
        $resolvedDest = (Resolve-Path $DestinationPath -ErrorAction Stop).Path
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

    $SkipPatterns = @('pagefile\.sys$', 'hiberfil\.sys$', 'swapfile\.sys$','\$RECYCLE\.BIN', 'System Volume Information')
    
    [array]$files = Get-ChildItem -Path $resolvedSource -File -ErrorAction SilentlyContinue

    foreach ($file in $files) {
        $stats.Processed++

        $skip = $false
        foreach ($pattern in $SkipPatterns) {
            if ($file.FullName -match $pattern) { $skip = $true; break }
        }
        if ($skip) { continue }

        $ext = $file.Extension.ToLowerInvariant()
        $targetCategory = "Others"

        foreach ($category in $Categories.Keys) {
            if ($Categories[$category] -contains $ext) {
                $targetCategory = $category
                break
            }
        }

        $targetDir = Join-Path -Path $resolvedDest -ChildPath $targetCategory
        $destinationFile = Join-Path -Path $targetDir -ChildPath $file.Name

        if ($DryRun) {
            Write-Host "[DRY-RUN] Would move: $($file.FullName)" -ForegroundColor Cyan
            $stats.Moved++
        } else {
            if (-not (Test-Path $targetDir)) {
                try {
                    New-Item -ItemType Directory -Path $targetDir -Force -ErrorAction Stop | Out-Null
                } catch {
                    $stats.Errors++
                }
            }

            if (-not (Test-Path $destinationFile)) {
                try {
                    Move-Item -Path $file.FullName -Destination $targetDir -ErrorAction Stop
                    $stats.Moved++
                    if (Get-Command Write-Log -ErrorAction SilentlyContinue) {
                        Write-Log -Message "Moved: $($file.Name) → $targetCategory"
                    }
                } catch {
                    $stats.Errors++
                }
            }
        }
    }

    return $stats
}
Export-ModuleMember -Function Organize-Files
