param(
    [Parameter(Mandatory)][string]$Godot,
    [ValidateRange(1,240)][int]$FrameLimit = 20,
    [ValidateRange(0,10000)][int]$LaunchSpacingMs = 1900,
    [switch]$StartAtSocket,
    [switch]$Continuous,
    [switch]$Combat,
    [switch]$HeadlessCombat,
    [string]$LogRoot = $env:TEMP
)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
$engine = (Resolve-Path -LiteralPath $Godot).Path
$probe = Join-Path $PSScriptRoot 'probe_stream_multiplayer.gd'
$logs = Join-Path (Resolve-Path -LiteralPath $LogRoot).Path ('radion-stream-compare-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $logs | Out-Null
$originalAppData = $env:APPDATA

function Invoke-Probe([string]$Mode, [string]$Flag) {
    $directory = Join-Path $logs $Mode
    New-Item -ItemType Directory -Path $directory | Out-Null
    $processes = [Collections.Generic.List[System.Diagnostics.Process]]::new()
    try {
        foreach ($slot in 0..5) {
            $env:APPDATA = Join-Path $directory "profile-$slot"
            New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
            $log = Join-Path $directory "$slot.log"
            $display = if ($Combat -and -not $HeadlessCombat -and $slot -le 1) { "--resolution 640x360 --position $($slot * 650),80" } else { "--headless" }
            $arguments = "$display --max-fps $FrameLimit --path `"$project`" --log-file `"$log`" --script `"$probe`" -- `"$directory`" $slot $Flag"
            if ($Continuous) { $arguments += " --continuous" }
            if ($Combat) { $arguments += " --combat" }
            $window = if ($Combat -and -not $HeadlessCombat -and $slot -le 1) { 'Normal' } else { 'Hidden' }
            $process = Start-Process -FilePath $engine -WindowStyle $window -PassThru -ArgumentList $arguments
            $processes.Add($process)
            if ($slot -eq 0) {
                $readyPattern = if ($StartAtSocket) { "^HOST_SOCKET" } else { "^BOUND" }
                $deadline = (Get-Date).AddSeconds(50)
                while ((Get-Date) -lt $deadline -and -not $process.HasExited) {
                    if ((Test-Path -LiteralPath $log) -and (Select-String -LiteralPath $log -Pattern $readyPattern -Quiet)) {
                        break
                    }
                    Start-Sleep -Milliseconds 250
                }
                if ($process.HasExited -or (Get-Date) -ge $deadline) {
                    if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log | Write-Host }
                    throw "Host did not bind. See $log"
                }
            } elseif ($LaunchSpacingMs -gt 0 -and $slot -lt 5) {
                Start-Sleep -Milliseconds $LaunchSpacingMs
            }
        }
        $deadline = (Get-Date).AddSeconds(112)
        while ((Get-Date) -lt $deadline -and ($processes | Where-Object { -not $_.HasExited })) {
            Start-Sleep -Milliseconds 500
        }
        Write-Host "$Mode logs: $directory"
        Get-ChildItem -LiteralPath $directory -Filter '*.log' |
            Select-String -Pattern '^RESULT|^COMBAT_|^CONTINUOUS|^VISIBILITY_MISMATCH|^STREAM_PHASE|^ERROR:|^SCRIPT ERROR' |
            ForEach-Object { Write-Host "$($_.Filename) $($_.Line)" }
        $errors = Get-ChildItem -LiteralPath $directory -Filter "*.log" |
            Select-String -Pattern "^ERROR:|^SCRIPT ERROR"
        $badExit = $processes | Where-Object { -not $_.HasExited -or $_.ExitCode -ne 0 }
        if ($errors -or $badExit) { return $false }
        if ($Mode -eq "on") {
            $hostTransitions = @(Get-Content -LiteralPath (Join-Path $directory "0.log") |
                Where-Object { $_ -match "^STREAM_PHASE " })
            $industrialTransitions = Get-Content -LiteralPath (Join-Path $directory "4.log") |
                Where-Object { $_ -match "^STREAM_PHASE " } |
                ForEach-Object { ($_ -split " ")[-1] }
            if ($hostTransitions.Count -ne 1 -or $hostTransitions[0] -notmatch " 0$" -or
                ($industrialTransitions -join ",") -notmatch "(^|,)1(?:,[23])*,0,1(,|$)") {
                Write-Host "Expected the host to remain resident and guest 4 to unload, reload and unload."
                return $false
            }
        }
        return $true
    } finally {
        $processes | Where-Object { -not $_.HasExited } | Stop-Process
    }
}

try {
    if ($Combat) {
        if (-not (Invoke-Probe 'combat' '--stream-industrial')) { exit 1 }
    } else {
        $control = Invoke-Probe 'off' '--fully-loaded-world'
        $streaming = Invoke-Probe 'on' '--stream-industrial'
        if (-not ($control -and $streaming)) { exit 1 }
    }
} finally {
    $env:APPDATA = $originalAppData
}
