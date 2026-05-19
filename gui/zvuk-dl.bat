@echo off
:: zvuk-dl GUI launcher
:: Двойной клик — запускает PowerShell-скрипт и сразу скрывает консольное окно.
start "" /min powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0zvuk-dl-gui.ps1"
