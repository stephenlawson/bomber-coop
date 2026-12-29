@echo off
rem Starts the game. Finds Godot from the GODOT setting, the PATH, or your Tools folder.
setlocal
set "EXE=%GODOT%"
if not defined EXE for %%G in (godot.exe) do set "EXE=%%~$PATH:G"
if not defined EXE for %%G in ("%USERPROFILE%\Tools\godot-4.8\Godot_v4.8-stable_win64.exe") do if exist %%G set "EXE=%%~G"
if not defined EXE (
  echo Godot 4.8 was not found. Get it from https://godotengine.org/download
  echo then set GODOT to the full path of the exe and try again.
  pause
  exit /b 1
)
rem Always import first, or new files from an update would be missing.
echo Getting the game ready. The first time takes a minute or two.
"%EXE%" --headless --path "%~dp0." --import >nul 2>&1
start "" "%EXE%" --path "%~dp0." -- %*
