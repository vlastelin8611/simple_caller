@echo off
chcp 65001 > nul
cd /d "%~dp0"
echo.
echo ==========================================
echo       YTalk - Быстрая компиляция
echo ==========================================
echo.

echo [1/3] Очистка проекта...
flutter clean
if %errorlevel% neq 0 (
    echo ОШИБКА: flutter clean не выполнился
    pause
    exit /b %errorlevel%
)

echo.
echo [2/3] Получение зависимостей...
flutter pub get
if %errorlevel% neq 0 (
    echo ОШИБКА: flutter pub get не выполнился
    pause
    exit /b %errorlevel%
)

echo.
echo [3/3] Компиляция в EXE...
flutter build windows --release
if %errorlevel% neq 0 (
    echo ОШИБКА: Компиляция не удалась
    pause
    exit /b %errorlevel%
)

echo.
echo ==========================================
echo       КОМПИЛЯЦИЯ УСПЕШНА!
echo ==========================================
echo.
echo EXE файл находится в:
echo %CD%\build\windows\x64\runner\Release\ytalk.exe
echo.
echo Скопируйте всю папку Release на другие ПК
echo.
pause
