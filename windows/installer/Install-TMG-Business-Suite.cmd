@echo off
title TMG Business Suite - 1-Click Installer
echo ========================================================
echo   Installing TMG Business Suite (Enterprise POS & Studio)
echo ========================================================
set "INSTALL_DIR=%LocalAppData%\TMG Business Suite"
if not exist "%INSTALL_DIR%" mkdir "%INSTALL_DIR%"
xcopy "%~dp0TMG_Business_Suite\*" "%INSTALL_DIR%\" /E /I /Y >nul
powershell -NoProfile -Command "$ws = New-Object -ComObject WScript.Shell; $s = $ws.CreateShortcut([Environment]::GetFolderPath('Desktop') + '\TMG Business Suite.lnk'); $s.TargetPath = '%INSTALL_DIR%\tmg_app.exe'; $s.WorkingDirectory = '%INSTALL_DIR%'; $s.Description = 'TMG Business Suite'; $s.Save()"
echo Installed successfully! Launching TMG Business Suite...
start "" "%INSTALL_DIR%\tmg_app.exe"
exit