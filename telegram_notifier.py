"""
GreenArc BZ Telegram Notifier
Beautiful, minimalist trade notifications with screenshots
"""

import os
import json
import requests
from datetime import datetime
from pathlib import Path
from typing import Optional, Dict, Any
import logging

# Setup logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


class TelegramNotifier:
    """Aesthetic Telegram notifier for GreenArc BZ trades"""

    def __init__(self, bot_token: str, chat_id: str):
        """
        Initialize Telegram notifier

        Args:
            bot_token: Telegram bot token from @BotFather
            chat_id: Your Telegram chat ID
        """
        self.bot_token = bot_token
        self.chat_id = chat_id
        self.base_url = f"https://api.telegram.org/bot{bot_token}"

        # Session emojis (aesthetic and minimal)
        self.session_emojis = {
            "Asia": "🌏",
            "London": "🏰",
            "NY AM": "🗽",
            "NY PM": "🌆"
        }

        # Direction emojis
        self.direction_emojis = {
            "LONG": "🟢",
            "SHORT": "🔴"
        }

        # Test connection
        self._test_connection()

    def _test_connection(self) -> bool:
        """Test Telegram connection"""
        try:
            response = requests.get(f"{self.base_url}/getMe", timeout=5)
            if response.status_code == 200:
                logger.info("✅ Telegram connected successfully")
                return True
            else:
                logger.error(f"❌ Telegram connection failed: {response.status_code}")
                return False
        except Exception as e:
            logger.error(f"❌ Connection error: {e}")
            return False

    def send_message(self, message: str, parse_mode: str = "HTML") -> bool:
        """
        Send text message to Telegram

        Args:
            message: Message text
            parse_mode: Parsing mode (HTML or Markdown)

        Returns:
            Success status
        """
        try:
            url = f"{self.base_url}/sendMessage"
            payload = {
                "chat_id": self.chat_id,
                "text": message,
                "parse_mode": parse_mode,
                "disable_web_page_preview": True
            }

            response = requests.post(url, json=payload, timeout=10)

            if response.status_code == 200:
                logger.info("✅ Message sent")
                return True
            else:
                logger.error(f"❌ Failed to send message: {response.text}")
                return False

        except Exception as e:
            logger.error(f"❌ Error sending message: {e}")
            return False

    def send_photo(self, photo_path: str, caption: str = "") -> bool:
        """
        Send photo to Telegram

        Args:
            photo_path: Path to screenshot file
            caption: Photo caption

        Returns:
            Success status
        """
        try:
            if not os.path.exists(photo_path):
                logger.error(f"❌ Photo not found: {photo_path}")
                return False

            url = f"{self.base_url}/sendPhoto"

            with open(photo_path, 'rb') as photo:
                files = {'photo': photo}
                data = {
                    'chat_id': self.chat_id,
                    'caption': caption,
                    'parse_mode': 'HTML'
                }

                response = requests.post(url, files=files, data=data, timeout=30)

                if response.status_code == 200:
                    logger.info("✅ Screenshot sent")
                    return True
                else:
                    logger.error(f"❌ Failed to send photo: {response.text}")
                    return False

        except Exception as e:
            logger.error(f"❌ Error sending photo: {e}")
            return False

    def notify_entry(self, trade_data: Dict[str, Any], screenshot_path: Optional[str] = None) -> bool:
        """
        Send trade entry notification

        Args:
            trade_data: Dictionary containing trade information
            screenshot_path: Optional path to chart screenshot

        Example trade_data:
            {
                "direction": "LONG",
                "symbol": "XAUUSD",
                "entry": 2650.50,
                "sl": 2645.00,
                "tp": 2660.00,
                "lots": 0.5,
                "session": "London",
                "session_id": "LON_20261128_1530"
            }

        Returns:
            Success status
        """
        direction = trade_data.get("direction", "").upper()
        symbol = trade_data.get("symbol", "")
        entry = trade_data.get("entry", 0)
        sl = trade_data.get("sl", 0)
        tp = trade_data.get("tp", 0)
        lots = trade_data.get("lots", 0)
        session = trade_data.get("session", "Unknown")
        session_id = trade_data.get("session_id", "")

        # Calculate risk/reward
        risk_points = abs(entry - sl)
        reward_points = abs(tp - entry)
        rr_ratio = reward_points / risk_points if risk_points > 0 else 0

        # Get emojis
        dir_emoji = self.direction_emojis.get(direction, "⚪")
        sess_emoji = self.session_emojis.get(session, "📊")

        # Create beautiful message
        message = f"""<b>{dir_emoji} {direction} {sess_emoji}</b>

📈 <b>{symbol}</b> | {session} Session
━━━━━━━━━━━━━━━━━━━━

🔹 <b>Entry:</b> {entry:.2f}
🔹 <b>SL:</b> {sl:.2f} <i>(Risk: {risk_points:.1f} pts)</i>
🔹 <b>TP:</b> {tp:.2f} <i>(Reward: {reward_points:.1f} pts)</i>

💰 <b>R:R:</b> 1:{rr_ratio:.1f}
📊 <b>Size:</b> {lots:.2f} lots

🆔 {session_id}
⏰ {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}
"""

        # Send message
        if not self.send_message(message):
            return False

        # Send screenshot if provided
        if screenshot_path and os.path.exists(screenshot_path):
            caption = f"{dir_emoji} {direction} Entry | {symbol}"
            self.send_photo(screenshot_path, caption)

        return True

    def notify_exit(self, trade_data: Dict[str, Any], screenshot_path: Optional[str] = None) -> bool:
        """
        Send trade exit notification

        Args:
            trade_data: Dictionary containing exit information
            screenshot_path: Optional path to chart screenshot

        Example trade_data:
            {
                "direction": "LONG",
                "symbol": "XAUUSD",
                "entry": 2650.50,
                "exit": 2660.00,
                "pl": 95.00,
                "lots": 0.5,
                "session": "London",
                "exit_reason": "TP"
            }

        Returns:
            Success status
        """
        direction = trade_data.get("direction", "").upper()
        symbol = trade_data.get("symbol", "")
        entry = trade_data.get("entry", 0)
        exit_price = trade_data.get("exit", 0)
        pl = trade_data.get("pl", 0)
        lots = trade_data.get("lots", 0)
        session = trade_data.get("session", "Unknown")
        exit_reason = trade_data.get("exit_reason", "Manual")

        # Get emojis
        dir_emoji = self.direction_emojis.get(direction, "⚪")
        sess_emoji = self.session_emojis.get(session, "📊")
        pl_emoji = "💰" if pl >= 0 else "💸"

        # Exit type emoji
        exit_emojis = {
            "TP": "🎯",
            "SL": "🚨",
            "Manual": "👤",
            "BE": "⚖️"
        }
        exit_emoji = exit_emojis.get(exit_reason, "⏹️")

        # Calculate P/L percentage
        pl_percent = (pl / (lots * 10000)) * 100 if lots > 0 else 0

        # Create message
        message = f"""<b>{dir_emoji} {direction} CLOSED {sess_emoji}</b>

📈 <b>{symbol}</b> | {session}
━━━━━━━━━━━━━━━━━━━━

🔹 <b>Entry:</b> {entry:.2f}
🔹 <b>Exit:</b> {exit_price:.2f} {exit_emoji} <i>{exit_reason}</i>

💵 <b>P/L:</b> {pl_emoji} ${pl:.2f} <i>({pl_percent:+.2f}%)</i>
📊 <b>Position:</b> {lots:.2f} lots

⏰ {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}
"""

        # Send message
        if not self.send_message(message):
            return False

        # Send screenshot if provided
        if screenshot_path and os.path.exists(screenshot_path):
            caption = f"{dir_emoji} {direction} Exit | P/L: ${pl:.2f}"
            self.send_photo(screenshot_path, caption)

        return True

    def notify_update(self, update_data: Dict[str, Any]) -> bool:
        """
        Send trade update notification (SL/TP modification)

        Args:
            update_data: Dictionary containing update information

        Example update_data:
            {
                "ticket": 123456,
                "symbol": "XAUUSD",
                "update_type": "Breakeven",
                "old_sl": 2645.00,
                "new_sl": 2650.00,
                "old_tp": 2660.00,
                "new_tp": 2660.00
            }

        Returns:
            Success status
        """
        ticket = update_data.get("ticket", 0)
        symbol = update_data.get("symbol", "")
        update_type = update_data.get("update_type", "Update")
        old_sl = update_data.get("old_sl", 0)
        new_sl = update_data.get("new_sl", 0)
        old_tp = update_data.get("old_tp", 0)
        new_tp = update_data.get("new_tp", 0)

        # Update type emojis
        type_emojis = {
            "Breakeven": "⚖️",
            "Trailing": "📈",
            "Manual": "⚙️"
        }
        type_emoji = type_emojis.get(update_type, "⚙️")

        # Create message
        message = f"""<b>{type_emoji} TRADE UPDATE</b>

📈 <b>{symbol}</b>
🎫 <b>Ticket:</b> #{ticket}
📝 <b>Type:</b> {update_type}
━━━━━━━━━━━━━━━━━━━━

🔹 <b>SL:</b> {old_sl:.2f} → <b>{new_sl:.2f}</b>
🔹 <b>TP:</b> {old_tp:.2f} → <b>{new_tp:.2f}</b>

⏰ {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}
"""

        return self.send_message(message)

    def notify_session(self, session_data: Dict[str, Any]) -> bool:
        """
        Send session start/end notification

        Args:
            session_data: Dictionary containing session information

        Example session_data:
            {
                "session": "London",
                "event": "START",
                "symbol": "XAUUSD",
                "high": 2650.00,
                "low": 2640.00
            }

        Returns:
            Success status
        """
        session = session_data.get("session", "Unknown")
        event = session_data.get("event", "").upper()
        symbol = session_data.get("symbol", "")
        high = session_data.get("high", 0)
        low = session_data.get("low", 0)

        sess_emoji = self.session_emojis.get(session, "📊")
        event_emoji = "▶️" if event == "START" else "⏹️"

        message = f"""<b>{event_emoji} {sess_emoji} {session.upper()} SESSION {event}</b>

📈 <b>{symbol}</b>
⏰ {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}
"""

        if event == "END" and high > 0 and low > 0:
            session_range = high - low
            message += f"""
━━━━━━━━━━━━━━━━━━━━
📊 <b>Session Stats:</b>
   • High: {high:.2f}
   • Low: {low:.2f}
   • Range: {session_range:.2f} pts
"""

        return self.send_message(message)

    def notify_error(self, error_message: str, error_code: int = 0) -> bool:
        """
        Send error notification

        Args:
            error_message: Error description
            error_code: Error code

        Returns:
            Success status
        """
        message = f"""<b>🚨 SYSTEM ERROR</b>

⚠️ <b>Message:</b> {error_message}
🔢 <b>Code:</b> {error_code}

⏰ {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}

Please check the EA immediately.
"""

        return self.send_message(message)

    def send_startup_message(self) -> bool:
        """Send startup notification"""
        message = """<b>🔔 GreenArc BZ Connected</b>

✅ <b>System Online</b>
📊 Trade notifications enabled
📸 Screenshot capture ready

⏰ Started: """ + datetime.now().strftime('%Y-%m-%d %H:%M:%S') + """

Ready to trade! 🚀
"""
        return self.send_message(message)

    def send_shutdown_message(self) -> bool:
        """Send shutdown notification"""
        message = """<b>🔕 GreenArc BZ Disconnected</b>

⏰ Stopped: """ + datetime.now().strftime('%Y-%m-%d %H:%M:%S') + """

See you next time! 👋
"""
        return self.send_message(message)


def load_config(config_path: str = "telegram_config.json") -> Dict[str, str]:
    """
    Load Telegram configuration from JSON file

    Args:
        config_path: Path to config file

    Returns:
        Configuration dictionary
    """
    if not os.path.exists(config_path):
        # Create default config
        default_config = {
            "bot_token": "YOUR_BOT_TOKEN_HERE",
            "chat_id": "YOUR_CHAT_ID_HERE"
        }

        with open(config_path, 'w') as f:
            json.dump(default_config, f, indent=4)

        logger.warning(f"⚠️  Created default config at {config_path}")
        logger.warning("⚠️  Please edit with your bot token and chat ID")
        return default_config

    with open(config_path, 'r') as f:
        return json.load(f)


# Example usage
if __name__ == "__main__":
    # Load configuration
    config = load_config()

    # Initialize notifier
    notifier = TelegramNotifier(
        bot_token=config["bot_token"],
        chat_id=config["chat_id"]
    )

    # Send startup message
    notifier.send_startup_message()

    # Example: Send trade entry notification
    example_entry = {
        "direction": "LONG",
        "symbol": "XAUUSD",
        "entry": 2650.50,
        "sl": 2645.00,
        "tp": 2660.00,
        "lots": 0.5,
        "session": "London",
        "session_id": "LON_20261128_1530"
    }

    # notifier.notify_entry(example_entry)

    # Example: Send trade exit notification
    example_exit = {
        "direction": "LONG",
        "symbol": "XAUUSD",
        "entry": 2650.50,
        "exit": 2660.00,
        "pl": 95.00,
        "lots": 0.5,
        "session": "London",
        "exit_reason": "TP"
    }

    # notifier.notify_exit(example_exit)

    logger.info("✅ Telegram notifier ready!")
