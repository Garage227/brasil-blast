@echo off
rem Starts Brasil Blast in its own window, outside the Godot editor.
rem Looks for the Godot editor .exe next to this project folder (E:\Godot).
setlocal
set "PROJ=%~dp0"
set "GODOT="
for %%F in ("%PROJ%..\Godot*.exe" "%PROJ%..\*\Godot*.exe" "%PROJ%Godot*.exe") do (
  echo %%~nxF | findstr /i "console" >nul || if not defined GODOT set "GODOT=%%~fF"
)
if not defined GODOT (
  echo Nao achei o Godot .exe perto de %PROJ%
  echo Edite este arquivo e coloque o caminho em GODOT.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%PROJ%."
