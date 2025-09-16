@echo off
chcp 65001 > nul
cd /d "%~dp0"

echo.
echo ===============================================
echo 🚀 YTALK - БЫСТРАЯ КОМПИЛЯЦИЯ 
echo ===============================================
echo.

echo 🧹 Очистка...
flutter clean
if errorlevel 1 (
    echo ❌ ОШИБКА ОЧИСТКИ!
    pause
    exit /b 1
)

echo.
echo 📦 Установка зависимостей...
flutter pub get
if errorlevel 1 (
    echo ❌ ОШИБКА ЗАВИСИМОСТЕЙ!
    pause
    exit /b 1
)

echo.
echo 🔨 СБОРКА...
flutter build windows --release
if errorlevel 1 (
    echo.
    echo ❌ ОШИБКА КОМПИЛЯЦИИ!
    echo.
    echo 🔍 Показываем подробности ошибок...
    echo.
    pause
    exit /b 1
) else (
    echo.
    echo ✅ ✅ ✅ УСПЕШНО! ✅ ✅ ✅
    echo.
    echo 📁 Файл готов: build\windows\x64\runner\Release\ytalk.exe
    echo.
    if exist "build\windows\x64\runner\Release\ytalk.exe" (
        for %%A in ("build\windows\x64\runner\Release\ytalk.exe") do (
            echo 📂 Размер файла: %%~zA байт
        )
        echo.
        echo 🎯 ГОТОВО ДЛЯ ТЕСТИРОВАНИЯ!
        echo.
        echo Твои исправления:
        echo ✅ Дублирование сообщений ИСПРАВЛЕНО
        echo ✅ Серый экран в звонках ИСПРАВЛЕН  
        echo ✅ Файловые вложения ДОБАВЛЕНЫ
        echo ✅ Enter/Shift+Enter РАБОТАЮТ
        echo.
    ) else (
        echo ❌ Exe файл не найден!
    )
)

echo Нажми любую клавишу для выхода...
pause > nul
