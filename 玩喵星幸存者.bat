@echo off
if not exist "D:\ai_soft\dsh\tools\godot\Godot_v4.7.2-stable_win64_console.exe" (
  echo ERROR: Godot not found at D:\ai_soft\dsh\tools\godot\
  echo Please copy this message and send it to the assistant.
  pause
  exit /b
)
echo Starting Miao Xing Survivors...
echo If the game window does not appear, copy the text in this window to the assistant.
"D:\ai_soft\dsh\tools\godot\Godot_v4.7.2-stable_win64_console.exe" --path "D:\ai_soft\dsh\miaoxing"
echo.
echo ==== Game exited (code %errorlevel%) ====
pause
