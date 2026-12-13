$runtime = Join-Path $PSScriptRoot "..\..\root-3\runtime"
$out = Join-Path $PSScriptRoot "runtime-data.json"

$completed = @(
    Get-ChildItem "$runtime\completed\*.json" -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending |
    ForEach-Object {
        Get-Content $_.FullName -Raw | ConvertFrom-Json
    }
)

$failed = @(
    Get-ChildItem "$runtime\failed\*.json" -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending |
    ForEach-Object {
        Get-Content $_.FullName -Raw | ConvertFrom-Json
    }
)

$data = [ordered]@{
    runtime = "ONLINE"
    router = "FrontierAgent"
    worker = "SovereignWorker"
    generated_at = (Get-Date).ToUniversalTime().ToString("o")
    completed_count = $completed.Count
    failed_count = $failed.Count
    latest_jobs = @($completed | Select-Object -First 10)
}

$data | ConvertTo-Json -Depth 6 | Set-Content $out -Encoding utf8

Get-Content $out -Raw
