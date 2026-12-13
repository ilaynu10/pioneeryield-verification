$root = $PSScriptRoot
$http = [Net.HttpListener]::new()
$http.Prefixes.Add("http://localhost:8765/")
$http.Start()

while ($http.IsListening) {
    $c = $http.GetContext()
    $name = $c.Request.Url.AbsolutePath.TrimStart("/")
    if (!$name) { $name = "index.html" }

    $file = Join-Path $root $name

    if (Test-Path $file -PathType Leaf) {
        $bytes = [IO.File]::ReadAllBytes($file)

        $c.Response.ContentType = switch ([IO.Path]::GetExtension($file)) {
            ".html" { "text/html; charset=utf-8" }
            ".json" { "application/json; charset=utf-8" }
            default { "application/octet-stream" }
        }

        $c.Response.ContentLength64 = $bytes.Length
        $c.Response.OutputStream.Write($bytes,0,$bytes.Length)
    }
    else {
        $c.Response.StatusCode = 404
    }

    $c.Response.Close()
}
