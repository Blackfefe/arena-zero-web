$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = (Resolve-Path -LiteralPath (Split-Path -Parent $MyInvocation.MyCommand.Path)).Path
$url = 'http://localhost:8000/'

function Test-ArenaZeroServer {
    try {
        $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 2
        return ($response.StatusCode -eq 200 -and $response.Content -match 'ARENA ZERO')
    } catch {
        return $false
    }
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add($url)
try {
    $listener.Start()
} catch {
    if (Test-ArenaZeroServer) {
        Write-Host 'ARENA ZERO ja esta rodando em http://localhost:8000.' -ForegroundColor Green
        Write-Host 'Abrindo a partida existente. Nao foi iniciado outro servidor.' -ForegroundColor Cyan
        Start-Process $url
        exit 0
    }
    Write-Host 'A porta 8000 esta ocupada por outro programa.' -ForegroundColor Red
    Write-Host 'Feche a janela do servidor anterior do ARENA ZERO ou encerre o programa que usa a porta 8000.' -ForegroundColor Yellow
    Write-Host $_.Exception.Message
    exit 1
}

Write-Host ''
Write-Host 'ARENA ZERO - WILDWOOD TEST BUILD' -ForegroundColor Yellow
Write-Host 'Servidor local ativo em http://localhost:8000' -ForegroundColor Green
Write-Host 'Deixe esta janela aberta durante o teste. Pressione Ctrl+C para encerrar.' -ForegroundColor Gray
Start-Process $url

$types = @{
    '.html' = 'text/html; charset=utf-8'
    '.js'   = 'text/javascript; charset=utf-8'
    '.css'  = 'text/css; charset=utf-8'
    '.png'  = 'image/png'
    '.jpg'  = 'image/jpeg'
    '.jpeg' = 'image/jpeg'
    '.svg'  = 'image/svg+xml'
    '.txt'  = 'text/plain; charset=utf-8'
    '.json' = 'application/json; charset=utf-8'
}
while ($listener.IsListening) {
    $context = $listener.GetContext()
    try {
        $relative = [Uri]::UnescapeDataString($context.Request.Url.AbsolutePath.TrimStart('/'))
        if ([string]::IsNullOrWhiteSpace($relative)) { $relative = 'index.html' }
        $candidate = [System.IO.Path]::GetFullPath((Join-Path $root $relative))
        $rootPrefix = $root.TrimEnd([System.IO.Path]::DirectorySeparatorChar) + [System.IO.Path]::DirectorySeparatorChar
        if (-not $candidate.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase) -and $candidate -ne (Join-Path $root 'index.html')) {
            $context.Response.StatusCode = 404
            $payload = [Text.Encoding]::UTF8.GetBytes('Not found')
            $context.Response.OutputStream.Write($payload, 0, $payload.Length)
        } elseif (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
            $context.Response.StatusCode = 404
            $payload = [Text.Encoding]::UTF8.GetBytes('Not found')
            $context.Response.OutputStream.Write($payload, 0, $payload.Length)
        } else {
            $extension = [System.IO.Path]::GetExtension($candidate).ToLowerInvariant()
            if ($types.ContainsKey($extension)) { $context.Response.ContentType = $types[$extension] } else { $context.Response.ContentType = 'application/octet-stream' }
            $context.Response.Headers['Cache-Control'] = 'no-store, no-cache, must-revalidate'
            $context.Response.Headers['Pragma'] = 'no-cache'
            $context.Response.Headers['Expires'] = '0'
            $bytes = [System.IO.File]::ReadAllBytes($candidate)
            $context.Response.ContentLength64 = $bytes.Length
            $context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        }
    } catch {
        try { $context.Response.StatusCode = 500 } catch { }
    } finally {
        try { $context.Response.OutputStream.Close() } catch { }
    }
}