@echo off
if not exist "D:\ai_soft\dsh\tools\godot\Godot_v4.7.2-stable_win64.exe" (
  echo Godot not found: D:\ai_soft\dsh\tools\godot\Godot_v4.7.2-stable_win64.exe
  pause
  exit /b
)
start "" "D:\ai_soft\dsh\tools\godot\Godot_v4.7.2-stable_win64.exe" --path "D:\ai_soft\dsh\miaoxing" res://tools/preview3d.tscn
