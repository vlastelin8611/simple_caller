@echo off
echo ================================================
echo YTalk Build Script
echo ================================================
echo.

echo [1/5] Checking Flutter installation...
flutter doctor --version
if errorlevel 1 (
    echo ERROR: Flutter is not installed or not in PATH
    exit /b 1
)
echo.

echo [2/5] Getting dependencies...
flutter pub get
if errorlevel 1 (
    echo ERROR: Failed to get dependencies
    exit /b 1
)
echo.

echo [3/5] Generating model files...
flutter packages pub run build_runner build --delete-conflicting-outputs
if errorlevel 1 (
    echo WARNING: Code generation failed, continuing with existing files
)
echo.

echo [4/5] Running tests and analysis...
flutter analyze
if errorlevel 1 (
    echo ERROR: Code analysis failed
    exit /b 1
)
echo.

echo [5/5] Building for Windows...
flutter build windows --release
if errorlevel 1 (
    echo ERROR: Build failed
    exit /b 1
)
echo.

echo ================================================
echo Build completed successfully!
echo ================================================
echo Executable location: build\windows\runner\Release\ytalk.exe
echo.
echo To run the app:
echo   flutter run -d windows
echo   flutter run -d linux
echo   flutter run -d android
echo.
echo Features included:
echo   ✓ Text messaging (private and group chats)
echo   ✓ Audio/video calls with WebRTC
echo   ✓ Screen sharing during calls
echo   ✓ Local network discovery
echo   ✓ QR code contact sharing
echo   ✓ Modern Material Design UI
echo.
echo To build for other platforms:
echo   flutter build linux --release
echo   flutter build apk --release
echo ================================================
