@echo off
set GODOT="C:\Users\reyna\AppData\Roaming\Godot-Manager\versions\4.7.2-stable\Godot_v4.7.2-stable_win64.exe"
%GODOT% --headless --path "%~dp0." -- --server --bandwidth=1000000 --upload-rate=700000
pause