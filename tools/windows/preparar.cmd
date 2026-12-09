@echo off
rem Prepara o terminal do jogo no Windows: roda preparar-wsl.sh dentro do WSL, com o seu usuario.
rem Para usar uma distribuicao que nao seja a padrao, defina TH_WSL_DISTRO (o jogo usa a mesma).
where wsl.exe >nul 2>nul || (echo O WSL nao esta instalado. O terminal do jogo precisa dele. & exit /b 1)
if defined TH_WSL_DISTRO (
  wsl.exe --distribution "%TH_WSL_DISTRO%" --cd "%~dp0." --exec bash ./preparar-wsl.sh
) else (
  wsl.exe --cd "%~dp0." --exec bash ./preparar-wsl.sh
)
