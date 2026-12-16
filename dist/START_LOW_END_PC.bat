@echo off
rem Запуск в режиме для слабых ПК: OpenGL-рендерер (лучше совместимость со старыми/встроенными видеокартами)
start "" "%~dp0SanMirado.exe" --rendering-method gl_compatibility --rendering-driver opengl3 -- --lowend
