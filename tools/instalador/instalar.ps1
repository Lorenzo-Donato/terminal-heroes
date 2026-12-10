# Instalador do Terminal Heroes para Windows (ADR 0012). Instalar e atualizar sao a mesma coisa:
# ele busca o release mais novo no GitHub e so baixa o que mudou. O jogo fica em
# %LOCALAPPDATA%\TerminalHeroes; o labd e a imagem do laboratorio ficam dentro do WSL 2 (ADR 0011).
#
#   Clique duas vezes em Instalar-Terminal-Heroes.cmd, ou no PowerShell:
#   irm https://github.com/Lorenzo-Donato/terminal-heroes/releases/latest/download/instalar.ps1 | iex
#
# Variaveis opcionais: TH_VERSAO (ex.: v0.2.0), TH_FORCAR=1 (refaz tudo), TH_WSL_DISTRO (distribuicao
# do WSL; o jogo usa a mesma).
#
# Este arquivo fica so em ASCII: o PowerShell 5.1 le scripts sem BOM como ANSI, e o "irm | iex" nao
# sabe a codificacao. Os textos com acento ficam no instalar-labd.sh, que roda no Linux.

# Distribuicoes do WSL que sao de outros programas (Docker Desktop, Rancher, Podman Desktop): nao
# servem para o laboratorio, mesmo quando viram a padrao do Windows.
$DistrosDeOutros = '^(docker-desktop|docker-desktop-data|rancher-desktop|rancher-desktop-data|podman-machine)'

# A distribuicao que o jogo vai usar: TH_WSL_DISTRO, a padrao (se for de uso geral) ou a primeira de
# uso geral. Vazio: nenhuma serve, e o instalador instala o Ubuntu.
function Escolher-Distro {
    if ($env:TH_WSL_DISTRO) { return $env:TH_WSL_DISTRO }
    $nomes = @(& wsl.exe --list --quiet | ForEach-Object { ($_ -replace "`0", '').Trim() } | Where-Object { $_ })
    if ($LASTEXITCODE -ne 0) { return '' }
    $uteis = @($nomes | Where-Object { $_ -notmatch $DistrosDeOutros })
    if ($uteis.Count -eq 0) { return '' }
    $padrao = & wsl.exe --list --verbose | ForEach-Object { $_ -replace "`0", '' } | Where-Object { $_ -match '^\s*\*' } |
        ForEach-Object { (($_ -replace '^\s*\*\s*', '') -split '\s+')[0] } | Select-Object -First 1
    if ($padrao -and ($uteis -contains $padrao)) { return $padrao }
    return $uteis[0]
}

function Instalar-TerminalHeroes {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue' # a barra de progresso deixa o download do PowerShell 5.1 muito lento
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    [Console]::OutputEncoding = [Text.Encoding]::UTF8 # a saida do Linux vem em UTF-8
    $env:WSL_UTF8 = '1' # e a do wsl.exe tambem, em vez de UTF-16

    $repo = 'Lorenzo-Donato/terminal-heroes'
    $destino = Join-Path $env:LOCALAPPDATA 'TerminalHeroes'
    # 1. WSL 2 com uma distribuicao de uso geral e um usuario que nao seja root.
    if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
        throw 'Este Windows nao tem o WSL. O Terminal Heroes precisa do Windows 10 (2004 ou mais novo) ou do Windows 11.'
    }
    $nomeDistro = Escolher-Distro # sem 2>$null la dentro: no PowerShell 5.1, redirecionar o stderr com Stop vira erro
    if (-not $nomeDistro) {
        Write-Host '== Instalando o WSL com o Ubuntu (o Windows vai pedir permissao de administrador)' -ForegroundColor Cyan
        & wsl.exe --install --distribution Ubuntu-24.04
        Write-Host ''
        Write-Host 'Quase la. Se o Windows pedir, reinicie o computador. Depois abra "Ubuntu" no menu Iniciar,' -ForegroundColor Yellow
        Write-Host 'crie o seu usuario e senha do Linux e rode este instalador de novo.' -ForegroundColor Yellow
        return
    }
    $distro = @('--distribution', $nomeDistro)
    Write-Host "== Usando a distribuicao $nomeDistro do WSL" -ForegroundColor Cyan
    $kernel = (& wsl.exe @distro --exec uname -r | Out-String).Trim()
    if ($LASTEXITCODE -ne 0) { throw "O WSL nao conseguiu abrir a distribuicao $nomeDistro. Abra ela no menu Iniciar uma vez e tente de novo." }
    if ($kernel -notmatch 'WSL2') {
        throw "A distribuicao $nomeDistro roda no WSL 1 ($kernel). Converta com: wsl --set-version $nomeDistro 2"
    }
    if ((& wsl.exe @distro --exec id -u | Out-String).Trim() -eq '0') {
        throw "O usuario padrao de $nomeDistro e o root. Abra $nomeDistro, crie um usuario comum (adduser) e defina como padrao."
    }

    # 2. Qual versao instalar.
    $versao = $env:TH_VERSAO
    if (-not $versao) {
        $versao = (Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -Headers @{ 'User-Agent' = 'TerminalHeroes' }).tag_name
    }
    if (-not $versao) { throw 'Nao achei nenhum release do Terminal Heroes.' }
    $instalada = ''
    if (Test-Path "$destino\versao") { $instalada = (Get-Content "$destino\versao" -Raw).Trim() }
    $distroGravada = ''
    if (Test-Path "$destino\wsl-distro") { $distroGravada = (Get-Content "$destino\wsl-distro" -Raw).Trim() }
    if ($instalada -eq $versao -and $distroGravada -eq $nomeDistro -and -not $env:TH_FORCAR -and (Test-Path "$destino\jogo\TerminalHeroes.exe")) {
        Write-Host "O Terminal Heroes $versao ja esta instalado. (TH_FORCAR=1 reinstala.)" -ForegroundColor Green
        return
    }
    $base = "https://github.com/$repo/releases/download/$versao"
    Write-Host "== Terminal Heroes $versao" -ForegroundColor Cyan

    $temp = Join-Path ([IO.Path]::GetTempPath()) ("terminal-heroes-" + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $temp | Out-Null
    try {
        Invoke-WebRequest "$base/SHA256SUMS" -OutFile "$temp\SHA256SUMS" -UseBasicParsing
        $somas = @{}
        foreach ($linha in Get-Content "$temp\SHA256SUMS") {
            $partes = $linha -split '\s+', 2
            if ($partes.Count -eq 2) { $somas[$partes[1].TrimStart('*')] = $partes[0].ToLower() }
        }
        function Baixar([string]$nome) {
            Invoke-WebRequest "$base/$nome" -OutFile "$temp\$nome" -UseBasicParsing
            $hash = (Get-FileHash "$temp\$nome" -Algorithm SHA256).Hash.ToLower()
            if ($hash -ne $somas[$nome]) { throw "O arquivo $nome chegou diferente do publicado (sha256 nao confere)." }
        }

        # 3. labd e imagem do laboratorio, dentro do WSL (baixados direto no disco do Linux).
        Baixar 'instalar-labd.sh'
        $script = (& wsl.exe @distro --exec wslpath -a "$temp\instalar-labd.sh" | Out-String).Trim()
        & wsl.exe @distro --cd '~' --exec bash $script $base $versao
        if ($LASTEXITCODE -ne 0) { throw 'A parte do WSL nao terminou (veja as mensagens acima).' }

        # 4. O jogo, so se mudou.
        New-Item -ItemType Directory -Path $destino -Force | Out-Null
        $hashJogo = $somas['terminal-heroes-windows.zip']
        $hashInstalado = ''
        if (Test-Path "$destino\jogo.sha256") { $hashInstalado = (Get-Content "$destino\jogo.sha256" -Raw).Trim() }
        if ($hashInstalado -ne $hashJogo -or -not (Test-Path "$destino\jogo\TerminalHeroes.exe")) {
            Write-Host '== Baixando o jogo' -ForegroundColor Cyan
            Baixar 'terminal-heroes-windows.zip'
            if (Test-Path "$destino\jogo.novo") { Remove-Item "$destino\jogo.novo" -Recurse -Force }
            Expand-Archive "$temp\terminal-heroes-windows.zip" -DestinationPath "$destino\jogo.novo"
            if (Test-Path "$destino\jogo") { Remove-Item "$destino\jogo" -Recurse -Force }
            Move-Item "$destino\jogo.novo" "$destino\jogo"
            Set-Content "$destino\jogo.sha256" $hashJogo -Encoding ASCII
        }

        # 5. Atalhos: jogar e atualizar (o atualizar baixa sempre o instalador mais novo).
        Baixar 'Instalar-Terminal-Heroes.cmd'
        Copy-Item "$temp\Instalar-Terminal-Heroes.cmd" "$destino\Atualizar.cmd" -Force
        $shell = New-Object -ComObject WScript.Shell
        $pastas = @([Environment]::GetFolderPath('Desktop'), (Join-Path ([Environment]::GetFolderPath('Programs')) 'Terminal Heroes'))
        foreach ($pasta in $pastas) {
            New-Item -ItemType Directory -Path $pasta -Force | Out-Null
            $atalho = $shell.CreateShortcut((Join-Path $pasta 'Terminal Heroes.lnk'))
            $atalho.TargetPath = "$destino\jogo\TerminalHeroes.exe"
            $atalho.WorkingDirectory = "$destino\jogo"
            $atalho.Save()
        }
        $atalho = $shell.CreateShortcut((Join-Path $pastas[1] 'Atualizar Terminal Heroes.lnk'))
        $atalho.TargetPath = "$destino\Atualizar.cmd"
        $atalho.WorkingDirectory = $destino
        $atalho.Save()

        Set-Content "$destino\wsl-distro" $nomeDistro -Encoding ASCII # o jogo abre o labd nesta distribuicao
        Set-Content "$destino\versao" $versao -Encoding ASCII
        Write-Host "== Pronto: Terminal Heroes $versao. Abra pelo atalho na area de trabalho ou no menu Iniciar." -ForegroundColor Green
    }
    finally {
        Remove-Item $temp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

try { Instalar-TerminalHeroes }
catch {
    Write-Host ''
    Write-Host "Nao deu para instalar: $($_.Exception.Message)" -ForegroundColor Red
}
