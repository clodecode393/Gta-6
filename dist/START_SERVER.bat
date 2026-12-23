@echo off
rem Сервер мультиплеера без окна игры. Остановить: закрыть это окно или файл stop в папке %APPDATA%\SanMirado_Server
chcp 65001 >nul
"%~dp0SanMirado.console.exe" --headless -- --server --public
pause
