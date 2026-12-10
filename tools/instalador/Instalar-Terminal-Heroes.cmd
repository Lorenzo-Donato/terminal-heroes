@echo off
rem Instala ou atualiza o Terminal Heroes no Windows. Baixa sempre o instalador mais novo do
rem GitHub (instalar.ps1), que so baixa o que mudou desde a ultima vez (ADR 0012).
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; try { $s = Invoke-RestMethod -UseBasicParsing https://github.com/Lorenzo-Donato/terminal-heroes/releases/latest/download/instalar.ps1 } catch { Write-Host 'Nao consegui baixar o instalador: sem internet, ou ainda nao ha versao publicada em https://github.com/Lorenzo-Donato/terminal-heroes/releases' -ForegroundColor Red; Write-Host $_.Exception.Message; exit 1 }; Invoke-Expression $s"
echo.
pause
