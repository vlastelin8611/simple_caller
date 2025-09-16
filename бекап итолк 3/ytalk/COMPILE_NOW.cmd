@echo off
title YTalk Compilation
echo ========================================
echo Compiling YTalk for Windows...
echo ========================================
echo.
flutter build windows --release
echo.
if errorlevel 0 (
    echo ========================================
    echo SUCCESS! EXE location:
    echo build\windows\x64\runner\Release\ytalk.exe
    echo ========================================
) else (
    echo ========================================
    echo COMPILATION FAILED!
    echo Check the errors above.
    echo ========================================
)
echo.
pause
