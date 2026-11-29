"""
GreenArc BZ Telegram Watcher
Monitors JSON files from MQL5 EA and sends Telegram notifications
"""

import os
import json
import time
import logging
from pathlib import Path
from datetime import datetime
from typing import Optional
from telegram_notifier import TelegramNotifier, load_config
from watchdog.observers import Observer
from watchdog.events import FileSystemEventHandler

# Setup logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


class TelegramFileWatcher(FileSystemEventHandler):
    """Watches for JSON files and sends Telegram notifications"""

    def __init__(self, notifier: TelegramNotifier, watch_folder: str):
        """
        Initialize watcher

        Args:
            notifier: TelegramNotifier instance
            watch_folder: Folder to watch for JSON files
        """
        self.notifier = notifier
        self.watch_folder = watch_folder
        self.processed_files = set()
        self.screenshot_folder = watch_folder

        logger.info(f"📂 Watching folder: {watch_folder}")

    def on_created(self, event):
        """Handle new file creation"""
        if event.is_directory:
            return

        file_path = event.src_path

        # Only process JSON files
        if not file_path.endswith('.json'):
            return

        # Avoid processing the same file twice
        if file_path in self.processed_files:
            return

        # Wait a bit to ensure file is fully written
        time.sleep(0.5)

        try:
            self.process_notification_file(file_path)
            self.processed_files.add(file_path)

            # Clean up processed file (optional)
            # os.remove(file_path)

        except Exception as e:
            logger.error(f"❌ Error processing {file_path}: {e}")

    def process_notification_file(self, file_path: str):
        """Process a notification JSON file"""
        try:
            with open(file_path, 'r') as f:
                data = json.load(f)

            notification_type = data.get('type', 'unknown')

            logger.info(f"📨 Processing {notification_type} notification")

            if notification_type == 'startup':
                self.handle_startup(data)
            elif notification_type == 'entry':
                self.handle_entry(data)
            elif notification_type == 'exit':
                self.handle_exit(data)
            elif notification_type == 'update':
                self.handle_update(data)
            elif notification_type == 'session':
                self.handle_session(data)
            elif notification_type == 'error':
                self.handle_error(data)
            elif notification_type == 'shutdown':
                self.handle_shutdown(data)
            else:
                logger.warning(f"⚠️  Unknown notification type: {notification_type}")

        except json.JSONDecodeError as e:
            logger.error(f"❌ Invalid JSON in {file_path}: {e}")
        except Exception as e:
            logger.error(f"❌ Error processing notification: {e}")

    def handle_startup(self, data: dict):
        """Handle startup notification"""
        self.notifier.send_startup_message()

    def handle_entry(self, data: dict):
        """Handle trade entry notification"""
        # Get screenshot path if exists
        screenshot_path = None
        if data.get('screenshot'):
            screenshot_path = os.path.join(self.screenshot_folder, data['screenshot'])
            if not os.path.exists(screenshot_path):
                screenshot_path = None

        # Send entry notification
        self.notifier.notify_entry(data, screenshot_path)

    def handle_exit(self, data: dict):
        """Handle trade exit notification"""
        # Get screenshot path if exists
        screenshot_path = None
        if data.get('screenshot'):
            screenshot_path = os.path.join(self.screenshot_folder, data['screenshot'])
            if not os.path.exists(screenshot_path):
                screenshot_path = None

        # Send exit notification
        self.notifier.notify_exit(data, screenshot_path)

    def handle_update(self, data: dict):
        """Handle trade update notification"""
        self.notifier.notify_update(data)

    def handle_session(self, data: dict):
        """Handle session notification"""
        self.notifier.notify_session(data)

    def handle_error(self, data: dict):
        """Handle error notification"""
        error_msg = data.get('message', 'Unknown error')
        error_code = data.get('error_code', 0)
        self.notifier.notify_error(error_msg, error_code)

    def handle_shutdown(self, data: dict):
        """Handle shutdown notification"""
        self.notifier.send_shutdown_message()


def find_mt5_data_folder() -> Optional[str]:
    """
    Try to find MT5 data folder automatically

    Returns:
        Path to MT5 data folder or None
    """
    # Common MT5 installation paths
    possible_paths = [
        os.path.join(os.getenv('APPDATA'), '..', 'Roaming', 'MetaQuotes', 'Terminal'),
        os.path.join(os.getenv('APPDATA'), 'MetaQuotes', 'Terminal'),
        'C:\\Program Files\\MetaTrader 5\\MQL5\\Files',
        'C:\\Program Files (x86)\\MetaTrader 5\\MQL5\\Files',
    ]

    for base_path in possible_paths:
        if os.path.exists(base_path):
            # Look for telegram_data folder
            for root, dirs, files in os.walk(base_path):
                if 'telegram_data' in dirs:
                    telegram_path = os.path.join(root, 'telegram_data')
                    logger.info(f"✅ Found MT5 data folder: {telegram_path}")
                    return telegram_path

    return None


def main():
    """Main function"""
    logger.info("=" * 60)
    logger.info("🤖 GreenArc BZ Telegram Watcher")
    logger.info("=" * 60)

    # Load configuration
    logger.info("📋 Loading configuration...")
    config = load_config()

    if config['bot_token'] == 'YOUR_BOT_TOKEN_HERE':
        logger.error("❌ Please set your Telegram bot token in telegram_config.json")
        logger.info("\n📖 Setup Instructions:")
        logger.info("1. Create a bot via @BotFather on Telegram")
        logger.info("2. Get your bot token")
        logger.info("3. Get your chat ID via @userinfobot")
        logger.info("4. Edit telegram_config.json with your credentials")
        return

    # Initialize notifier
    logger.info("🔗 Connecting to Telegram...")
    notifier = TelegramNotifier(
        bot_token=config['bot_token'],
        chat_id=config['chat_id']
    )

    # Find or set watch folder
    watch_folder = None

    # Try to auto-detect MT5 folder
    auto_folder = find_mt5_data_folder()
    if auto_folder:
        watch_folder = auto_folder
    else:
        # Manual folder specification
        logger.warning("⚠️  Could not auto-detect MT5 folder")
        logger.info("📂 Please enter the full path to your telegram_data folder:")
        logger.info("   Example: C:\\Users\\YourName\\AppData\\Roaming\\MetaQuotes\\Terminal\\XXXXX\\MQL5\\Files\\telegram_data")

        # For now, use a default
        watch_folder = input("\nEnter path (or press Enter to use current folder): ").strip()
        if not watch_folder:
            watch_folder = os.path.join(os.getcwd(), 'telegram_data')

    # Create folder if it doesn't exist
    if not os.path.exists(watch_folder):
        logger.info(f"📂 Creating watch folder: {watch_folder}")
        os.makedirs(watch_folder, exist_ok=True)

    logger.info(f"👀 Watching: {watch_folder}")
    logger.info("=" * 60)

    # Setup file watcher
    event_handler = TelegramFileWatcher(notifier, watch_folder)
    observer = Observer()
    observer.schedule(event_handler, watch_folder, recursive=False)
    observer.start()

    logger.info("✅ Watcher started! Waiting for trade notifications...")
    logger.info("💡 Press Ctrl+C to stop")
    logger.info("=" * 60)

    try:
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        logger.info("\n🛑 Stopping watcher...")
        observer.stop()
        observer.join()
        logger.info("👋 Goodbye!")


if __name__ == "__main__":
    main()
