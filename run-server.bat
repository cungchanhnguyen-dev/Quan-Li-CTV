@echo off
rem Chay backend thu nghiem cuc bo (giu nguyen du lieu). Bam dup file nay, de cua so mo trong luc dung ung dung.
rem Mo ung dung:   http://127.0.0.1:54321/app/index.html
rem Hop thu thu:   http://127.0.0.1:54321/outbox
rem Dung server:   bam Ctrl+C hoac dong cua so nay.
title Studio CTV - server thu nghiem
set PYTHONIOENCODING=utf-8
chcp 65001 >nul
cd /d "%~dp0dev\local-backend"
if not exist ".venv\Scripts\python.exe" (
    echo Chua cai moi truong Python cho backend. Xem muc 5 trong README.md.
    pause
    exit /b 1
)
".venv\Scripts\python.exe" server.py
echo.
echo Server da dung. Neu vua bao loi "address already in use" thi server dang chay o mot cua so khac.
pause
