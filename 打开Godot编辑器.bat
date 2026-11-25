@echo off
if not exist "D:\ai_soft\dsh\tools\godot\Godot_v4.7.2-stable_win64.exe" (
  echo ERROR: Godot not found at D:\ai_soft\dsh\tools\godot\
  echo Please copy this message and send it to the assistant.
  pause
  exit /b
)
echo Opening Godot editor...
"D:\ai_soft\dsh\tools\godot\Godot_v4.7.2-stable_win64.exe" -e --path "D:\ai_soft\dsh\miaoxing"
echo.
echo ==== Editor exited (code %errorlevel%) ====
pause
