@echo off
rem Instala ou atualiza o Terminal Heroes no Windows. Baixa sempre o instalador mais novo do
rem GitHub (instalar.ps1), que so baixa o que mudou desde a ultima vez (ADR 0012).
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12; irm https://github.com/Lorenzo-Donato/terminal-heroes/releases/latest/download/instalar.ps1 | iex"
echo.
pause
