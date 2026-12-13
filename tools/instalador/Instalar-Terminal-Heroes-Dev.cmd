@echo off
rem Instala ou atualiza o canal dev-main e abre o jogo ao terminar.
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; $env:TH_VERSAO = 'dev-main'; $env:TH_JOGAR = '1'; try { $s = Invoke-RestMethod -UseBasicParsing https://github.com/Lorenzo-Donato/terminal-heroes/releases/download/dev-main/instalar.ps1 } catch { Write-Host 'Nao consegui baixar o instalador da pre-release dev-main.' -ForegroundColor Red; Write-Host $_.Exception.Message; exit 1 }; Invoke-Expression $s"
set "RESULTADO=%ERRORLEVEL%"
echo.
pause
exit /b %RESULTADO%
