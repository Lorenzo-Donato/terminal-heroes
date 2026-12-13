# Regressao do instalador com pacotes locais e adaptadores descartaveis de WSL e atalhos.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\instalar.ps1"

$raiz = Join-Path ([IO.Path]::GetTempPath()) ('th-test-' + [IO.Path]::GetRandomFileName())
$envOriginal = @{}
foreach ($chave in 'LOCALAPPDATA', 'APPDATA', 'TH_VERSAO', 'TH_WSL_DISTRO', 'TH_JOGAR', 'TH_FORCAR') {
    $envOriginal[$chave] = [Environment]::GetEnvironmentVariable($chave)
}
$env:LOCALAPPDATA = "$raiz\Local"
$env:APPDATA = "$raiz\Roaming"
$env:TH_VERSAO = 'dev-main'
$env:TH_JOGAR = '1'
Remove-Item Env:\TH_WSL_DISTRO, Env:\TH_FORCAR -ErrorAction SilentlyContinue

$destino = "$env:LOCALAPPDATA\TerminalHeroes"
$exe = "$destino\jogo\TerminalHeroes.exe"
$save = "$env:APPDATA\Godot\app_userdata\Terminal Heroes\saves\slot.json"
$estado = @{
    Downloads = [Collections.Generic.List[string]]::new()
    Wsl = 0
    Lancamentos = 0
    FalhaWsl = $false
}

function Exigir($condicao, [string]$mensagem) {
    if (-not $condicao) { throw $mensagem }
}

function Invoke-RestMethod { @{ tag_name = 'v1.0.0' } }
function Invoke-WebRequest([string]$Uri, [string]$OutFile, [switch]$UseBasicParsing) {
    $nome = $Uri.Split('/')[-1]
    $versao = $Uri.Split('/')[-2]
    $estado.Downloads.Add($nome)
    Copy-Item -LiteralPath "$raiz\$versao\$nome" -Destination $OutFile
}
function wsl.exe {
    $global:LASTEXITCODE = 0
    if ($args -contains '--list') {
        if ($args -contains '--quiet') { return 'Ubuntu', 'Debian' }
        return '* Debian Running 2'
    }
    $exec = [Array]::IndexOf($args, '--exec')
    switch ($args[$exec + 1]) {
        uname { return '5.15.167.4-microsoft-standard-WSL2' }
        id { return '1000' }
        wslpath { return $args[-1] }
        bash {
            Exigir ($args[1] -eq 'Ubuntu') 'A atualizacao trocou de distro sem permissao.'
            Exigir (Test-Path -LiteralPath $args[-1]) 'O WSL nao recebeu a copia verificada do manifesto.'
            $estado.Wsl++
            if ($estado.FalhaWsl) { $global:LASTEXITCODE = 1 }
        }
        default { throw "Chamada WSL inesperada: $args" }
    }
}
function Criar-Atalhos([string]$destino, [string]$jogo) {
    Exigir (Test-Path -LiteralPath $jogo) 'O atalho aponta para um jogo ausente.'
}
function Get-Process {}
function Start-Process([string]$FilePath, [string]$WorkingDirectory) {
    Exigir ($FilePath -eq $exe) 'O instalador abriu um executavel inesperado.'
    $estado.Lancamentos++
}

function Montar-Pacote([string]$versao, [string]$commit, [string]$jogo) {
    $pasta = "$raiz\$versao"
    New-Item -ItemType Directory -Path $pasta -Force | Out-Null
    Copy-Item "$PSScriptRoot\instalar-labd.sh" $pasta
    if ($versao -eq 'dev-main') {
        Copy-Item "$PSScriptRoot\Instalar-Terminal-Heroes-Dev.cmd" $pasta
        Set-Content "$pasta\revisao.txt" $commit -Encoding ASCII
    } else {
        Copy-Item "$PSScriptRoot\Instalar-Terminal-Heroes.cmd" $pasta
    }
    $binario = "$raiz\TerminalHeroes.exe"
    if (-not (Test-Path "$pasta\terminal-heroes-windows.zip") -or (Get-Content $binario -Raw).Trim() -ne $jogo) {
        Set-Content $binario $jogo -Encoding ASCII
        Compress-Archive -LiteralPath $binario -DestinationPath "$pasta\terminal-heroes-windows.zip" -Force
    }
    Get-ChildItem -LiteralPath $pasta -File | Where-Object Name -ne SHA256SUMS | ForEach-Object {
        "{0}  {1}" -f (Get-FileHash -LiteralPath $_.FullName).Hash.ToLowerInvariant(), $_.Name
    } | Set-Content "$pasta\SHA256SUMS" -Encoding ASCII
}

function Exigir-Falha([string]$mensagem) {
    try { Instalar-TerminalHeroes }
    catch {
        Exigir ($_.Exception.Message -like "*$mensagem*") $_.Exception.Message
        return
    }
    throw "Esperava uma falha de instalacao: $mensagem"
}

try {
    New-Item -ItemType Directory -Path $destino, (Split-Path $save) -Force | Out-Null
    Set-Content "$destino\wsl-distro" 'Ubuntu' -Encoding ASCII
    Set-Content $save 'campanha' -Encoding ASCII
    Montar-Pacote 'dev-main' ('1' * 40) 'primeiro'
    Instalar-TerminalHeroes
    Exigir ((Get-Content "$destino\versao") -eq 'main@111111111111') 'Revisao incorreta na primeira instalacao.'
    Exigir ((Get-Content "$destino\Atualizar.cmd" -Raw).Contains('TH_VERSAO')) 'O atalho perdeu o canal dev-main.'
    Exigir ($estado.Lancamentos -eq 1) 'O instalador nao abriu o jogo.'

    $estado.Downloads.Clear()
    Instalar-TerminalHeroes
    Exigir (($estado.Downloads -join ',') -eq 'SHA256SUMS') 'A mesma revisao baixou arquivos novamente.'
    Exigir ($estado.Wsl -eq 1) 'A mesma revisao reinstalou o ambiente.'

    Set-Content $exe 'incompleto' -Encoding ASCII
    Instalar-TerminalHeroes
    Exigir ((Get-Content $exe) -eq 'primeiro') 'A mesma revisao nao reparou um executavel danificado.'

    $travaTeste = [IO.File]::Open("$destino\atualizacao.lock", 'Open', 'ReadWrite', 'None')
    try { Exigir-Falha 'atualizacao em andamento' }
    finally { $travaTeste.Dispose() }

    Montar-Pacote 'dev-main' ('2' * 40) 'segundo'
    Instalar-TerminalHeroes
    Exigir ((Get-Content "$destino\versao") -eq 'main@222222222222') 'A tag fixa impediu a atualizacao da revisao.'
    Exigir ((Get-Content $exe) -eq 'segundo') 'O binario Windows nao foi atualizado.'

    Montar-Pacote 'dev-main' ('3' * 40) 'segundo'
    $estado.Downloads.Clear()
    Instalar-TerminalHeroes
    Exigir (-not $estado.Downloads.Contains('terminal-heroes-windows.zip')) 'Baixou novamente um binario identico.'

    # O instalador estavel antigo grava a versao e o atalho, sem conhecer release.sha256.
    Set-Content "$destino\versao" 'v0.3.0' -Encoding ASCII
    Copy-Item "$PSScriptRoot\Instalar-Terminal-Heroes.cmd" "$destino\Atualizar.cmd" -Force
    Set-Content $exe 'estavel antigo' -Encoding ASCII
    Set-Content "$destino\jogo.sha256" ('0' * 64) -Encoding ASCII
    Instalar-TerminalHeroes
    Exigir ((Get-Content "$destino\versao") -eq 'main@333333333333') 'O cache impediu voltar do instalador estavel antigo.'
    Exigir ((Get-Content $exe) -eq 'segundo') 'Voltar ao dev-main manteve o executavel estavel.'
    $instalacoes = $estado.Wsl

    Montar-Pacote 'dev-main' ('4' * 40) 'terceiro'
    Add-Content "$raiz\dev-main\terminal-heroes-windows.zip" 'arquivo corrompido' -Encoding ASCII
    Exigir-Falha 'sha256 nao confere'
    Exigir ($estado.Wsl -eq $instalacoes) 'Um pacote invalido alterou o laboratorio.'
    Exigir ((Get-Content $exe) -eq 'segundo') 'Um pacote invalido removeu o jogo anterior.'

    Montar-Pacote 'dev-main' ('5' * 40) 'quarto'
    $estado.FalhaWsl = $true
    Exigir-Falha 'A parte do WSL nao terminou'
    Exigir ((Get-Content "$destino\versao") -eq 'main@333333333333') 'Uma falha no WSL marcou a revisao como instalada.'
    Exigir ((Get-Content $exe) -eq 'segundo') 'Uma falha no WSL substituiu o jogo anterior.'

    $estado.FalhaWsl = $false
    Remove-Item Env:\TH_VERSAO
    Montar-Pacote 'v1.0.0' '' 'estavel'
    Instalar-TerminalHeroes
    Exigir ((Get-Content "$destino\versao") -eq 'v1.0.0') 'O instalador nao voltou ao canal estavel.'
    Exigir (-not (Get-Content "$destino\Atualizar.cmd" -Raw).Contains('TH_VERSAO')) 'O atalho estavel ficou no dev-main.'
    Exigir ((Get-Content $save) -eq 'campanha') 'A atualizacao alterou o save.'
    Write-Host 'Instalador Windows: revisoes, WSL, downloads incrementais e recuperacao passaram.'
}
finally {
    foreach ($chave in $envOriginal.Keys) {
        [Environment]::SetEnvironmentVariable($chave, $envOriginal[$chave])
    }
    Remove-Item -LiteralPath $raiz -Recurse -Force -ErrorAction SilentlyContinue
}
