@echo off
chcp 936 >nul
cd /d "%~dp0"
title LearnHarness ZH Pack - restore
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0°²×°ºº»¯.ps1" -Restore %*
echo.
echo ---- done. press any key to close ----
pause >nul
