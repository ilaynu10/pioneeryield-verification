$root = $PSScriptRoot
$resolver = Join-Path (Split-Path (Split-Path $root -Parent) -Parent) "root-2\classifier\Resolve.ps1"

$http = [Net.HttpListener]::new()
$http.Prefixes.Add("http://localhost:8765/")
$http.Start()

$verifiedPioneer = $null
$historyRoot = Join-Path (Split-Path $root -Parent) "data\pioneer-case-history"
if (!(Test-Path $historyRoot -PathType Container)) {
    New-Item -ItemType Directory -Path $historyRoot -Force | Out-Null
}

Write-Host "FYLLC dashboard listening on http://localhost:8765/" -ForegroundColor Green

while ($http.IsListening) {
    $c = $http.GetContext()

    try {
        $path = $c.Request.Url.AbsolutePath

        if ($path -eq "/resolve" -and $c.Request.HttpMethod -eq "POST") {
            $reader = [IO.StreamReader]::new(
                $c.Request.InputStream,
                $c.Request.ContentEncoding
            )

            $text = $reader.ReadToEnd()
            $reader.Close()

            if ([string]::IsNullOrWhiteSpace($text)) {
                $c.Response.StatusCode = 400
                $json = '{"error":"Pioneer issue text is required."}'
            }
            elseif (!(Test-Path $resolver -PathType Leaf)) {
                $c.Response.StatusCode = 500
                $json = '{"error":"Resolver script not found."}'
            }
            else {
                if ($null -eq $verifiedPioneer -or [string]::IsNullOrWhiteSpace([string]$verifiedPioneer.username)) {
                    $c.Response.StatusCode = 401
                    $json = '{"error":"Verified Pioneer identity required."}'
                }
                else {
                    $json = & $resolver -Text $text -PioneerUsername ([string]$verifiedPioneer.username)
                    if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
                        throw "Resolver failed with exit code $LASTEXITCODE."
                    }
                    $case=$json|ConvertFrom-Json
                    $case|Add-Member -Force NoteProperty captured_at (Get-Date).ToUniversalTime().ToString("o")
                    $safeUsername=([string]$verifiedPioneer.username)-replace '[^A-Za-z0-9._-]','_'
                    $historyFile=Join-Path $historyRoot ($safeUsername+".jsonl")
                    Add-Content $historyFile ($case|ConvertTo-Json -Compress) -Encoding utf8
                    $c.Response.StatusCode = 200
                }
            }

            $bytes = [Text.Encoding]::UTF8.GetBytes([string]$json)
            $c.Response.ContentType = "application/json; charset=utf-8"
            $c.Response.ContentLength64 = $bytes.Length
            $c.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        }
        elseif ($path -eq "/history" -and $c.Request.HttpMethod -eq "GET") {
    if ($null -eq $verifiedPioneer -or [string]::IsNullOrWhiteSpace([string]$verifiedPioneer.username)) {
        $c.Response.StatusCode = 401
        $json = '{"error":"Verified Pioneer identity required."}'
    }
    else {
        $safeUsername = ([string]$verifiedPioneer.username) -replace '[^A-Za-z0-9._-]','_'
        $historyFile = Join-Path $historyRoot ($safeUsername + ".jsonl")

        if (Test-Path $historyFile -PathType Leaf) {
            $records = @(Get-Content $historyFile | Where-Object { $_.Trim() } | ForEach-Object { $_ | ConvertFrom-Json })
        }
        else {
            $records = @()
        }

        $json = $records | ConvertTo-Json -Compress -Depth 10
        if ($records.Count -eq 0) { $json = '[]' }

        $c.Response.StatusCode = 200
    }

    $bytes = [Text.Encoding]::UTF8.GetBytes($json)
    $c.Response.ContentType = "application/json; charset=utf-8"
    $c.Response.ContentLength64 = $bytes.Length
    $c.Response.OutputStream.Write($bytes, 0, $bytes.Length)
}

else {
            $name = $path.TrimStart("/")

            if (!$name) {
                $name = "index.html"
            }

            $file = Join-Path $root $name

            if (Test-Path $file -PathType Leaf) {
                $bytes = [IO.File]::ReadAllBytes($file)

                $c.Response.ContentType = switch ([IO.Path]::GetExtension($file)) {
                    ".html" { "text/html; charset=utf-8" }
                    ".json" { "application/json; charset=utf-8" }
                    ".css"  { "text/css; charset=utf-8" }
                    ".js"   { "text/javascript; charset=utf-8" }
                    default { "application/octet-stream" }
                }

                $c.Response.StatusCode = 200
                $c.Response.ContentLength64 = $bytes.Length
                $c.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            }
            elseif ($path -eq "/pi/verify" -and $c.Request.HttpMethod -eq "POST") {
            $reader = [IO.StreamReader]::new(
                $c.Request.InputStream,
                $c.Request.ContentEncoding
            )
            $accessToken = $reader.ReadToEnd()
            $reader.Close()

            if ([string]::IsNullOrWhiteSpace($accessToken)) {
                $c.Response.StatusCode = 400
                $json = '{"error":"Pi access token is required."}'
            }
            else {
                try {
                    $headers = @{ Authorization = "Bearer $accessToken" }
                    $verified = Invoke-RestMethod -Uri "https://api.minepi.com/v2/me" -Headers $headers -Method Get
                    $verifiedPioneer = $verified
                    $json = $verified | ConvertTo-Json -Compress
                    $c.Response.StatusCode = 200
                }
                catch {
                    $c.Response.StatusCode = 401
                    $json = '{"error":"Pi identity verification failed."}'
                }
            }

            $bytes = [Text.Encoding]::UTF8.GetBytes([string]$json)
            $c.Response.ContentType = "application/json; charset=utf-8"
            $c.Response.ContentLength64 = $bytes.Length
            $c.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        }
        else {
                $c.Response.StatusCode = 404
            }
        }
    }
    catch {
        $c.Response.StatusCode = 500
        $bytes = [Text.Encoding]::UTF8.GetBytes(
            (@{ error = $_.Exception.Message } | ConvertTo-Json -Compress)
        )
        $c.Response.ContentType = "application/json; charset=utf-8"
        $c.Response.ContentLength64 = $bytes.Length
        $c.Response.OutputStream.Write($bytes, 0, $bytes.Length)
    }
    finally {
        $c.Response.Close()
    }
}



