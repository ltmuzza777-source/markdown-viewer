@echo off
rem Markdown Viewer - Windows test launcher.
rem Drag a .md file onto this file, or right-click a .md file >
rem Open with > Choose another app > browse to this file.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0viewer.ps1" %*
