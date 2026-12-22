@echo off
if not exist "%~dp0WeaponFOV.ps1" (
    echo WeaponFOV.ps1 is missing. Extract the whole WeaponFOV_Tool folder from the zip first.
    pause
    exit /b 1
)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0WeaponFOV.ps1"
