@echo off
echo ================================================
echo         YTalk Development Runner
echo ================================================
echo.

REM Change to the script's directory  
cd /d "%~dp0"
echo Current directory: %CD%
echo.

REM Check if it's the first run
if not exist "pubspec.lock" (
    echo First run detected. Getting dependencies...
    flutter pub get
    echo.
)

REM Show options
echo Choose action:
echo [1] Run in Debug mode (hot reload)
echo [2] Build Release EXE  
echo [3] Clean project
echo [4] View logs folder
echo [5] Exit
echo.
set /p choice=Enter choice (1-5): 

if "%choice%"=="1" goto debug
if "%choice%"=="2" goto release  
if "%choice%"=="3" goto clean
if "%choice%"=="4" goto logs
if "%choice%"=="5" goto exit
goto debug

:debug
echo.
echo Running in debug mode...
flutter run -d windows
goto end

:release
echo.
echo Building release version...
call build_release.bat
goto end

:clean
echo.
echo Cleaning project...
flutter clean
echo Clean completed.
goto end

:logs
echo.
if exist "logs" (
    echo Opening logs folder...
    explorer logs
) else (
    echo No logs folder found. Run the app first to generate logs.
)
goto end

:exit
echo Goodbye!
exit /b 0

:end
echo.
echo Press any key to continue...
pause > nul
