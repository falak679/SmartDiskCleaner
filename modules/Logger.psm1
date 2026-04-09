function Write-Log {
    param (
        [Parameter(Mandatory=$true)]
        [string]$Message,
        
        [Parameter(Mandatory=$false)]
        [string]$LogFile = "logs\cleanup.log"
    )

    try {
        $baseDir = (Resolve-Path (Join-Path $PSScriptRoot "..") -ErrorAction SilentlyContinue).Path
        if (-not $baseDir) { return }

        $fullLogPath = Join-Path -Path $baseDir -ChildPath $LogFile
        $logDir = Split-Path $fullLogPath -Parent
        
        if (-not (Test-Path $logDir)) {
            New-Item -ItemType Directory -Path $logDir -Force -ErrorAction SilentlyContinue | Out-Null
        }

        $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
        $logEntry = "[$timestamp] $Message"

        # Explicitly ignore errors natively so logging never crashes execution
        Add-Content -Path $fullLogPath -Value $logEntry -ErrorAction SilentlyContinue
    } catch {
        # Absolute silent trap ensures thread integrity
    }
}
Export-ModuleMember -Function Write-Log
