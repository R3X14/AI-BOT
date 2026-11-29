@echo off
echo ========================================
echo GreenArc Telegram Bot - Quick Setup
echo ========================================
echo.

REM Check if Python is installed
python --version >nul 2>&1
if %errorlevel% neq 0 (
    echo [ERROR] Python is not installed or not in PATH!
    echo Please install Python from https://python.org
    pause
    exit /b 1
)

echo [OK] Python is installed
echo.

REM Install dependencies
echo [1/3] Installing dependencies...
pip install -r requirements.txt
if %errorlevel% neq 0 (
    echo [WARNING] Some packages may not have installed correctly
)
echo.

REM Create config if not exists
if not exist "telegram_config.json" (
    echo [2/3] Creating configuration file...
    echo {
    echo     "bot_token": "YOUR_BOT_TOKEN_HERE",
    echo     "chat_id": "YOUR_CHAT_ID_HERE"
    echo } > telegram_config.json
    echo.
    echo [INFO] Please edit telegram_config.json with your credentials!
    echo.
)

echo [3/3] Done!
echo.
echo ========================================
echo Next Steps:
echo 1. Edit telegram_config.json with your Bot Token & Chat ID
echo 2. Run: python standalone_telegram_bot.py
echo ========================================
echo.
pause
