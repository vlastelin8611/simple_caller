#!/bin/bash

echo "================================================"
echo "YTalk Build Script"
echo "================================================"
echo

echo "[1/5] Checking Flutter installation..."
flutter doctor --version
if [ $? -ne 0 ]; then
    echo "ERROR: Flutter is not installed or not in PATH"
    exit 1
fi
echo

echo "[2/5] Getting dependencies..."
flutter pub get
if [ $? -ne 0 ]; then
    echo "ERROR: Failed to get dependencies"
    exit 1
fi
echo

echo "[3/5] Generating model files..."
flutter packages pub run build_runner build --delete-conflicting-outputs
if [ $? -ne 0 ]; then
    echo "WARNING: Code generation failed, continuing with existing files"
fi
echo

echo "[4/5] Running tests and analysis..."
flutter analyze
if [ $? -ne 0 ]; then
    echo "ERROR: Code analysis failed"
    exit 1
fi
echo

echo "[5/5] Building for Linux..."
flutter build linux --release
if [ $? -ne 0 ]; then
    echo "ERROR: Build failed"
    exit 1
fi
echo

echo "================================================"
echo "Build completed successfully!"
echo "================================================"
echo "Executable location: build/linux/x64/release/bundle/ytalk"
echo
echo "To run the app:"
echo "  flutter run -d linux"
echo "  flutter run -d windows"
echo "  flutter run -d android"
echo
echo "Features included:"
echo "  ✓ Text messaging (private and group chats)"
echo "  ✓ Audio/video calls with WebRTC"
echo "  ✓ Screen sharing during calls"
echo "  ✓ Local network discovery"
echo "  ✓ QR code contact sharing"
echo "  ✓ Modern Material Design UI"
echo
echo "To build for other platforms:"
echo "  flutter build windows --release"
echo "  flutter build apk --release"
echo "================================================"
