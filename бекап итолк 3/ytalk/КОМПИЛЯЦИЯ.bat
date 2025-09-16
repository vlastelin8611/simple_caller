@echo off
chcp 65001 >nul
title YTalk Compilation

echo ============================================
echo 🚀 YTalk - Компиляция и сборка
echo ============================================
echo.

:menu
echo Выберите действие:
echo.
echo [1] Очистить кэш и пересобрать (РЕКОМЕНДУЕТСЯ)
echo [2] Просто собрать release
echo [3] Запуск в debug режиме  
echo [4] Показать логи
echo [5] Выход
echo.
set /p choice="Введите номер (1-5): "

if "%choice%"=="1" goto clean_build
if "%choice%"=="2" goto build_only
if "%choice%"=="3" goto debug_run
if "%choice%"=="4" goto show_logs
if "%choice%"=="5" goto end
goto menu

:clean_build
echo.
echo 🧹 Очистка кэша...
flutter clean
if errorlevel 1 (
    echo ❌ Ошибка очистки!
    pause
    goto menu
)

echo.
echo 📦 Получение зависимостей...
flutter pub get
if errorlevel 1 (
    echo ❌ Ошибка получения зависимостей!
    pause
    goto menu
)

echo.
echo 🔨 Сборка release версии...
flutter build windows --release
if errorlevel 1 (
    echo ❌ Ошибка сборки!
    pause
    goto menu
) else (
    echo.
    echo ✅ Сборка завершена успешно!
    echo.
    echo 📁 Файл находится в:
    echo build\windows\x64\runner\Release\ytalk.exe
    echo.
)
pause
goto menu

:build_only
echo.
echo 🔨 Сборка release версии...
flutter build windows --release
if errorlevel 1 (
    echo ❌ Ошибка сборки!
    pause
    goto menu
) else (
    echo.
    echo ✅ Сборка завершена!
    echo 📁 build\windows\x64\runner\Release\ytalk.exe
    echo.
)
pause
goto menu

:debug_run
echo.
echo 🐛 Запуск в debug режиме...
flutter run -d windows
pause
goto menu

:show_logs
echo.
echo 📋 Последние логи:
if exist "logs" (
    dir logs /b /o-d
    echo.
    set /p logfile="Введите имя файла лога для просмотра: "
    if exist "logs\%logfile%" (
        type "logs\%logfile%"
    ) else (
        echo Файл не найден!
    )
) else (
    echo Папка логов не найдена!
)
pause
goto menu

:end
echo.
echo Досвидания! 👋
timeout 2 >nul
exit /b 0
