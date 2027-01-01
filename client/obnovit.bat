@echo off
rem Launcher runs this before every start: Prism/Freesm sets INST_JAVA.
set "PACK=https://raw.githubusercontent.com/KirillSuper/super_main/main/pack.toml"
if not "%~1"=="" set "PACK=%~1"
cd /d "%~dp0"
goto run
rem The next 3 lines stay at byte 330: an older copy replaced while running resumes there. -----------
if errorlevel 1 echo [UPDATE] Update failed, starting the game with what is already installed.
if exist after-update.ps1 powershell -NoProfile -ExecutionPolicy Bypass -File after-update.ps1
exit /b 0
:run
if not defined INST_JAVA set "INST_JAVA=java"
rem The installer comes by a direct link: the GitHub API answers 403 when many people share one address.
if not exist packwiz-installer.jar curl.exe -fsSL --retry 2 --connect-timeout 15 -o packwiz-installer.tmp "https://github.com/packwiz/packwiz-installer/releases/download/v0.5.14/packwiz-installer.jar"
if exist packwiz-installer.tmp certutil -hashfile packwiz-installer.tmp SHA256 | findstr /i "c9f646908d340d84773948a9a7d98bc1dae250d35e1016dc6e2b8459760b5598" >nul && move /y packwiz-installer.tmp packwiz-installer.jar >nul
if exist packwiz-installer.tmp del packwiz-installer.tmp
set "BOOT="
if exist packwiz-installer.jar set "BOOT=--bootstrap-no-update"
rem One block: cmd reads it whole, so this file may be replaced while it runs.
(
"%INST_JAVA%" -jar packwiz-installer-bootstrap.jar %BOOT% -g -s client "%PACK%"
if errorlevel 1 echo [UPDATE] Update failed, starting the game with what is already installed.
if exist after-update.ps1 powershell -NoProfile -ExecutionPolicy Bypass -File after-update.ps1
exit /b 0
)
