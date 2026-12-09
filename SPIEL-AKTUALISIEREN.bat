@echo off
chcp 65001 >nul
title Park Builder Tycoon - Modelle und Sounds hochladen
cd /d "%~dp0"
echo.
echo  ==========================================================
echo   Park Builder Tycoon: 3D-Modelle und Sounds hochladen
echo  ==========================================================
echo.
set "PY="
where py >nul 2>nul && set "PY=py -3"
if not defined PY where python >nul 2>nul && set "PY=python"
if not defined PY (
  echo  Python fehlt noch. Es wird jetzt automatisch installiert ...
  echo  ^(Falls ein Fenster fragt, auf "Ja" klicken.^)
  winget install -e --id Python.Python.3.12 --accept-package-agreements --accept-source-agreements
  echo.
  echo  Fertig. Bitte dieses Fenster schliessen und SPIEL-AKTUALISIEREN.bat
  echo  noch einmal doppelklicken.
  pause
  exit /b
)
%PY% tools\upload_assets.py %*
echo.
pause
