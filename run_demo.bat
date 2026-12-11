@echo off
REM 《凤凰 · 逸剑风云决》 Demo 启动器
setlocal

set "GODOT=D:\Godot\Godot_v4.7.2-stable_win64.exe"
set "PROJ=%~dp0"

if not exist "%GODOT%" (
  echo [错误] 找不到 Godot 引擎：%GODOT%
  echo 请修改本文件里的 GODOT 路径，或用 Godot 编辑器打开本目录。
  pause
  exit /b 1
)

start "" "%GODOT%" --path "%PROJ%"
exit /b 0
