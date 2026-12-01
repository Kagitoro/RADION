param([Parameter(Mandatory)][string]$Godot)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$engine = (Resolve-Path -LiteralPath $Godot).Path
$probe = Join-Path $PSScriptRoot 'probe_multiplayer_lifecycle.gd'
$logs = Join-Path $env:TEMP ('radion-lifecycle-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $logs | Out-Null
$originalAppData = $env:APPDATA
$processes = [Collections.Generic.List[System.Diagnostics.Process]]::new()
try {
    foreach ($role in @('host', 'guest')) {
        $env:APPDATA = Join-Path $logs $role
        New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
        $log = Join-Path $logs "$role.log"
        $arguments = "--headless --max-fps 20 --path `"$project`" --log-file `"$log`" --script `"$probe`" -- `"$logs`" $role"
        $processes.Add((Start-Process -FilePath $engine -WindowStyle Hidden -PassThru -ArgumentList $arguments))
    }
    $deadline = (Get-Date).AddSeconds(170)
    while ((Get-Date) -lt $deadline -and ($processes | Where-Object { -not $_.HasExited })) {
        Start-Sleep -Milliseconds 500
    }
    Write-Host "Lifecycle logs: $logs"
    foreach ($role in @('host', 'guest')) {
        $log = Join-Path $logs "$role.log"
        if (Test-Path -LiteralPath $log) {
            Select-String -LiteralPath $log -Pattern '^LIFECYCLE|^SCRIPT ERROR|^ERROR:' |
                ForEach-Object { Write-Host "$role $($_.Line)" }
        }
    }
    if ($processes | Where-Object { -not $_.HasExited -or $_.ExitCode -ne 0 }) {
        exit 1
    }
    exit 0
} finally {
    foreach ($process in $processes) {
        if (-not $process.HasExited) { Stop-Process -Id $process.Id -Force }
    }
    $env:APPDATA = $originalAppData
}
