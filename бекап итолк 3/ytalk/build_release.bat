@echo off
echo ================================================
echo         YTalk Release Compiler
echo ================================================
echo.

REM Change to project directory
cd /d "%~dp0"
echo Current directory: %CD%
echo.

REM Step 1: Clean
echo [1/4] Cleaning previous build...
flutter clean
if %errorlevel% neq 0 (
    echo ERROR: Flutter clean failed!
    pause
    exit /b 1
)
echo Clean completed successfully.
echo.

REM Step 2: Get dependencies  
echo [2/4] Getting dependencies...
flutter pub get
if %errorlevel% neq 0 (
    echo ERROR: Flutter pub get failed!
    pause
    exit /b 1
)
echo Dependencies installed successfully.
echo.

REM Step 3: Build release
echo [3/4] Building Windows release (this may take a few minutes)...
flutter build windows --release --verbose
if %errorlevel% neq 0 (
    echo ERROR: Build failed! Check the output above for details.
    pause
    exit /b 1
)
echo Build completed successfully.
echo.

REM Step 4: Show result
echo [4/4] Build complete!
echo.
echo ================================================
echo         BUILD SUCCESSFUL!
echo ================================================
echo.
echo EXE file location:
echo %CD%\build\windows\x64\runner\Release\ytalk.exe
echo.
echo To distribute: Copy the entire Release folder
echo %CD%\build\windows\x64\runner\Release\
echo.
echo Logs will be created in: %CD%\logs\
echo.

REM Try to open the Release folder
if exist "build\windows\x64\runner\Release" (
    echo Opening Release folder...
    explorer "build\windows\x64\runner\Release"
)

echo Press any key to exit...
pause > nul
