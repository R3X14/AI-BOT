@echo off
title GreenArc Telegram Bot - Running...
echo ========================================
echo GreenArc Telegram Bot Started
echo ========================================
echo.
echo Press Ctrl+C to stop the bot
echo.

python standalone_telegram_bot.py

if %errorlevel% neq 0 (
    echo.
    echo [ERROR] Bot crashed or failed to start!
    echo Check telegram_config.json is properly configured.
    echo.
    pause
)
