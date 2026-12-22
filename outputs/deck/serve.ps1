# Local server for the slide deck (localhost only).
# Run: powershell -ExecutionPolicy Bypass -File outputs\deck\serve.ps1   (stop with Ctrl+C)
param([int]$Port = 8000)

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
# Only the deck folder and the images it uses are served.
$allowed = @((Join-Path $root 'outputs\deck\'), (Join-Path $root 'outputs\visuals\'), (Join-Path $root 'raw\images\'))
$types = @{ '.html' = 'text/html; charset=utf-8'; '.png' = 'image/png'; '.jpg' = 'image/jpeg' }

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "Serving http://localhost:$Port/"

while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    try {
        $path = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath)
        if ($path -eq '/') {
            $deck = Get-ChildItem -LiteralPath $PSScriptRoot -Filter *.html | Select-Object -First 1
            $ctx.Response.Redirect("/outputs/deck/" + [Uri]::EscapeDataString($deck.Name))
        } else {
            $file = [IO.Path]::GetFullPath((Join-Path $root $path.TrimStart('/')))
            $ok = $allowed | Where-Object { $file.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }
            if ($ok -and $types.ContainsKey([IO.Path]::GetExtension($file)) -and (Test-Path -LiteralPath $file -PathType Leaf)) {
                $bytes = [IO.File]::ReadAllBytes($file)
                $ctx.Response.ContentType = $types[[IO.Path]::GetExtension($file)]
                $ctx.Response.ContentLength64 = $bytes.Length
                $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            } else {
                $ctx.Response.StatusCode = 404
            }
        }
    } catch {
        # The browser can drop a connection midway; keep serving.
    } finally {
        try { $ctx.Response.Close() } catch {}
    }
}
