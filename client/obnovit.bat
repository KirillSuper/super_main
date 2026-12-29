@echo off
rem Launcher runs this before every start: Prism/Freesm sets INST_JAVA.
set "PACK=https://raw.githubusercontent.com/KirillSuper/super_main/main/pack.toml"
if not "%~1"=="" set "PACK=%~1"
cd /d "%~dp0"
if not defined INST_JAVA set "INST_JAVA=java"
"%INST_JAVA%" -jar packwiz-installer-bootstrap.jar -g -s client "%PACK%"
if errorlevel 1 echo [UPDATE] Update failed, starting the game with what is already installed.
if exist after-update.ps1 powershell -NoProfile -ExecutionPolicy Bypass -File after-update.ps1
exit /b 0
