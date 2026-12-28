param(
    [Parameter(Mandatory = $true)][string]$Project,
    [Parameter(Mandatory = $true)][string]$Output,
    [Parameter(Mandatory = $true)][string]$Godot
)

$ErrorActionPreference = 'Stop'
$started = Get-Date
$sampler = Start-Job -ArgumentList $started -ScriptBlock {
    param($started)
    $previous = @{}
    while ($true) {
        $now = Get-Date
        $cpu = 0.0
        $found = $false
        foreach ($process in Get-Process -Name 'Godot_v4.8-stable_win64*' -ErrorAction SilentlyContinue) {
            try {
                if ($process.StartTime -lt $started) { continue }
                $key = [string]$process.Id
                $seconds = $process.TotalProcessorTime.TotalSeconds
                if ($previous.ContainsKey($key)) {
                    $elapsed = ($now - $previous[$key].Time).TotalSeconds
                    if ($elapsed -gt 0) { $cpu += 100 * ($seconds - $previous[$key].Cpu) / $elapsed }
                    $found = $true
                }
                $previous[$key] = @{ Time = $now; Cpu = $seconds }
            } catch {}
        }
        if ($found) {
            $gpu = $null
            try { $gpu = [double]((& nvidia-smi.exe --query-gpu=utilization.gpu --format=csv,noheader,nounits | Select-Object -First 1).Trim()) } catch {}
            [pscustomobject]@{ time = $now.ToString('o'); cpu_one_core_percent = $cpu; gpu_device_percent = $gpu }
        }
        Start-Sleep -Seconds 1
    }
}
try {
    Start-Sleep -Seconds 2
    $env:APPDATA = Join-Path ([System.IO.Path]::GetTempPath()) ('snake-measure-' + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    $env:LOCALAPPDATA = $env:APPDATA
    & $Godot --path $Project --rendering-method forward_plus --resolution 960x540 --disable-vsync --script res://Tests/PolishProfile.gd -- ("res://Tests/" + $Output + ".json")
    if ($LASTEXITCODE -ne 0) { throw "Godot exited with code $LASTEXITCODE" }
} finally {
    Stop-Job $sampler
    $samples = @(Receive-Job $sampler)
    Remove-Job $sampler
    $summary = @{
        logical_processors = [Environment]::ProcessorCount
        samples = @($samples | Select-Object time, cpu_one_core_percent, gpu_device_percent)
    }
    $summary | ConvertTo-Json -Depth 5 | Set-Content -Encoding utf8 (Join-Path $Project ("Tests/" + $Output + "Util.json"))
}
