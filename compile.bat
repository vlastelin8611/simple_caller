@echo off
echo Compiling YTalk for Windows...
flutter build windows --release
echo.
echo Compilation completed!
echo EXE location: build\windows\x64\runner\Release\ytalk.exe
pause
