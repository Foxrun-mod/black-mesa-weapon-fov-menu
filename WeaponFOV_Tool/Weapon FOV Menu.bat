@echo off
title Weapon FOV Menu for Black Mesa
if not exist "%~dp0WeaponFOV.ps1" (
    echo WeaponFOV.ps1 is missing. Extract the whole WeaponFOV_Tool folder from the zip first.
    pause
    exit /b 1
)
echo Opening the Weapon FOV Menu...
echo Leave this window open while you use the menu. It closes when you close the menu.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0WeaponFOV.ps1"
if errorlevel 1 pause
