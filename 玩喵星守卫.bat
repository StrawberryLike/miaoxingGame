@echo off
if not exist "D:\ai_soft\dsh\tools\godot\Godot_v4.7.2-stable_win64_console.exe" (
  echo Godot not found: D:\ai_soft\dsh\tools\godot
  pause
  exit /b
)
cd /d "D:\ai_soft\dsh"
"D:\ai_soft\dsh\tools\godot\Godot_v4.7.2-stable_win64_console.exe" --path "D:\ai_soft\dsh\miaoxing"
pause
