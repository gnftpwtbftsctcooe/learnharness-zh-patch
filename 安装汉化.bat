@echo off
chcp 936 >nul
cd /d "%~dp0"
title LearnHarness ZH Pack
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0°²×°ºº»¯.ps1" %*
echo.
echo ---- done. press any key to close ----
pause >nul
