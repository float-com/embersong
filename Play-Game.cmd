@echo off
setlocal
set "GODOT_EXE=D:\code\tools\godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT_EXE%" (
  echo [ERROR] Godot 4.8 executable not found at: %GODOT_EXE%
  pause
  exit /b 1
)
if not exist "%~dp0project.godot" (
  echo [INFO] project.godot not created yet. Run CODEX_M1_PROMPT.md with Codex first!
  pause
  exit /b 1
)
start "" "%GODOT_EXE%" --path "%~dp0."
