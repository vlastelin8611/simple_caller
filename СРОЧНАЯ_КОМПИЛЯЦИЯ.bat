@echo off
chcp 65001 > nul 2>&1
cd /d "%~dp0"

echo ========================================
echo 🚀 СРОЧНАЯ КОМПИЛЯЦИЯ YTALK
echo ========================================
echo.

echo 🧹 Очистка кэша...
call flutter clean
if errorlevel 1 (
    echo ❌ ОШИБКА ОЧИСТКИ!
    pause
    exit /b 1
)

echo.
echo 📦 Обновление зависимостей...
call flutter pub get
if errorlevel 1 (
    echo ❌ ОШИБКА ЗАВИСИМОСТЕЙ!
    pause
    exit /b 1
)

echo.
echo 🔨 СБОРКА RELEASE...
call flutter build windows --release
if errorlevel 1 (
    echo.
    echo ❌ ОШИБКА КОМПИЛЯЦИИ!
    echo.
    echo Показываем последние ошибки:
    call flutter build windows --release --verbose | tail -20
    echo.
    pause
    exit /b 1
) else (
    echo.
    echo ✅ ✅ ✅ УСПЕШНО СОБРАНО! ✅ ✅ ✅
    echo.
    echo 📁 Файл: build\windows\x64\runner\Release\ytalk.exe
    echo 📂 Размер:
    if exist "build\windows\x64\runner\Release\ytalk.exe" (
        for %%A in ("build\windows\x64\runner\Release\ytalk.exe") do echo    %%~zA байт
        echo.
        echo 🎉 ГОТОВО ДЛЯ ТЕСТИРОВАНИЯ!
    ) else (
        echo ❌ Файл не найден!
    )
    echo.
)

pause
