$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Repositorio publico exclusivo do ARENA ZERO. Nenhum outro repositorio e acessado.
$owner = 'Blackfefe'
$repo = 'arena-zero-web'
$branch = 'main'
$root = (Resolve-Path -LiteralPath $PSScriptRoot).Path
$localManifest = Join-Path $root 'version.json'
$rawBase = "https://raw.githubusercontent.com/$owner/$repo/$branch"
$archiveUrl = "https://codeload.github.com/$owner/$repo/zip/refs/heads/$branch"
$tempRoot = Join-Path $env:TEMP ('ArenaZeroUpdate_' + [guid]::NewGuid().ToString('N'))
$url = 'http://localhost:8000/'

function Write-Info([string]$message) { Write-Host $message -ForegroundColor Cyan }
function Write-Ok([string]$message) { Write-Host $message -ForegroundColor Green }
function Write-Warn([string]$message) { Write-Host $message -ForegroundColor Yellow }
function Test-ArenaZeroServer {
    try {
        $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 2
        return ($response.StatusCode -eq 200 -and $response.Content -match 'ARENA ZERO')
    } catch { return $false }
}
function Stop-ArenaZeroServer {
    try {
        $serverScript = [System.IO.Path]::GetFullPath((Join-Path $root 'server.ps1'))
        $processes = Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
            ($_.Name -eq 'powershell.exe' -or $_.Name -eq 'pwsh.exe') -and
            $_.CommandLine -and
            $_.CommandLine.IndexOf($serverScript, [StringComparison]::OrdinalIgnoreCase) -ge 0
        }
        foreach ($process in $processes) {
            Write-Info 'Fechando o servidor anterior do ARENA ZERO...'
            Stop-Process -Id $process.ProcessId -Force -ErrorAction SilentlyContinue
        }
    } catch { }
    Start-Sleep -Milliseconds 900
}

Write-Host ''
Write-Host '=========================================' -ForegroundColor DarkYellow
Write-Host '       ARENA ZERO - ATUALIZADOR' -ForegroundColor Yellow
Write-Host '=========================================' -ForegroundColor DarkYellow
Write-Host ''

try {
    if (-not (Test-Path -LiteralPath $localManifest)) {
        throw 'Nao encontrei version.json nesta pasta. Extraia o pacote completo do ARENA ZERO antes de atualizar.'
    }
    $local = Get-Content -LiteralPath $localManifest -Raw | ConvertFrom-Json
    $localVersion = [version]$local.version
    Write-Info "Versao instalada: $($local.version)"

    Write-Info 'Consultando a versao publicada no GitHub...'
    try {
        $remote = Invoke-RestMethod -Uri "$rawBase/version.json" -Headers @{ 'Cache-Control' = 'no-cache' } -TimeoutSec 20
    } catch {
        throw "Nao consegui acessar https://github.com/$owner/$repo. O repositorio precisa existir, estar publico e conter version.json na raiz. Detalhe: $($_.Exception.Message)"
    }
    $remoteVersion = [version]$remote.version
    Write-Info "Versao disponivel: $($remote.version)"

    if ($remoteVersion -gt $localVersion) {
        Write-Host "Nova versao encontrada: $($remote.version)" -ForegroundColor Yellow
        Stop-ArenaZeroServer

        New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
        $archivePath = Join-Path $tempRoot 'arena-zero-main.zip'
        Write-Info 'Baixando os arquivos atualizados...'
        Invoke-WebRequest -Uri $archiveUrl -OutFile $archivePath -TimeoutSec 180

        $extractPath = Join-Path $tempRoot 'extraido'
        Expand-Archive -LiteralPath $archivePath -DestinationPath $extractPath -Force
        $newIndex = Get-ChildItem -LiteralPath $extractPath -Filter 'index.html' -File -Recurse | Select-Object -First 1
        if (-not $newIndex) { throw 'O pacote publicado nao contem index.html. Nenhum arquivo foi substituido.' }
        $source = $newIndex.Directory.FullName
        $required = @(
            'index.html','game.js','styles.css','styles.bundle.gz.b64',
            'server.ps1','INICIAR_ARENA_ZERO.bat','ATUALIZAR_ARENA_ZERO.bat','version.json',
            'game.bundle.gz.b64.part0a','game.bundle.gz.b64.part0b',
            'game.bundle.gz.b64.part0c','game.bundle.gz.b64.part0d',
            'game.bundle.gz.b64.part1','game.bundle.gz.b64.part2','game.bundle.gz.b64.part3'
        )
        foreach ($file in $required) {
            if (-not (Test-Path -LiteralPath (Join-Path $source $file))) {
                throw "O pacote do GitHub esta incompleto: falta $file. Nenhum arquivo foi substituido."
            }
        }
        $downloaded = Get-Content -LiteralPath (Join-Path $source 'version.json') -Raw | ConvertFrom-Json
        if ([version]$downloaded.version -ne $remoteVersion) { throw 'A versao do pacote baixado nao corresponde ao manifesto remoto. Atualizacao cancelada.' }

        $backupRoot = Join-Path $env:LOCALAPPDATA 'ArenaZero\backups'
        New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
        $backupPath = Join-Path $backupRoot ('backup_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
        New-Item -ItemType Directory -Path $backupPath -Force | Out-Null
        Write-Info 'Criando backup dos arquivos atuais...'
        & robocopy $root $backupPath /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NC /NS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw 'Nao foi possivel criar o backup. A atualizacao foi cancelada.' }

        Write-Info 'Instalando a nova versao...'
        & robocopy $source $root /E /R:2 /W:1 /NFL /NDL /NJH /NJS /NC /NS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "Falha ao copiar arquivos. Backup preservado em: $backupPath" }
        Write-Ok "ARENA ZERO atualizado para a versao $($remote.version)!"
        Write-Info "Backup anterior: $backupPath"
    } else {
        Write-Ok 'Nenhuma atualizacao encontrada. Sua versao ja e a mais recente.'
    }

    Write-Host ''
    if (Test-ArenaZeroServer) {
        Write-Ok 'O servidor ARENA ZERO ja esta ativo em localhost:8000.'
        Start-Process $url
        Write-Info 'Na aba do jogo, pressione F5 para recarregar.'
    } else {
        Write-Info 'Iniciando o servidor em http://localhost:8000 ...'
        $launcher = Join-Path $root 'INICIAR_ARENA_ZERO.bat'
        if (-not (Test-Path -LiteralPath $launcher)) { throw 'INICIAR_ARENA_ZERO.bat nao foi encontrado.' }
        Start-Process -FilePath $env:ComSpec -ArgumentList @('/c', ('"' + $launcher + '"')) -WorkingDirectory $root
        Write-Ok 'Servidor iniciado. Quando o jogo abrir, pressione F5 para recarregar.'
    }
} catch {
    Write-Host ''
    Write-Host $_.Exception.Message -ForegroundColor Red
    Write-Host ''
    Write-Warn 'O salvamento do navegador nao foi apagado. Verifique a mensagem e tente novamente.'
    exit 1
} finally {
    if (Test-Path -LiteralPath $tempRoot) { Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue }
}

Write-Host ''
Write-Host 'Pressione qualquer tecla para fechar...' -ForegroundColor Gray
try { $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown') } catch { }
