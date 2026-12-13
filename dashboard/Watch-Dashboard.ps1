$update = Join-Path $PSScriptRoot "Update-Dashboard.ps1"
$runtime = Join-Path $PSScriptRoot "..\..\root-3\runtime"
$lastState = ""

while ($true) {
    $state = @(
        Get-ChildItem "$runtime\completed\*.json","$runtime\failed\*.json" -ErrorAction SilentlyContinue |
        Sort-Object FullName |
        ForEach-Object { "$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" }
    ) -join ";"

    if ($state -ne $lastState) {
        & $update | Out-Null
        $lastState = $state
        Write-Host "[$(Get-Date -Format T)] Dashboard telemetry updated" -ForegroundColor Green
    }

    Start-Sleep -Seconds 2
}
