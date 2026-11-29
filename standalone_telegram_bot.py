"""
Standalone Minimalist Telegram Bot for MetaTrader 5
GreenArc BulletZone Strategy Assistant + Custom/Manual Trades Monitor
Zero changes required in your EA file.
"""

import time
import json
import logging
from datetime import datetime
from typing import Dict, Any, Optional, Tuple

import requests
import MetaTrader5 as mt5

# Setup Clean Console Logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s [%(levelname)s] %(message)s',
    datefmt='%H:%M:%S'
)
logger = logging.getLogger("GreenArcBot")

# ════════════════════════════════════════════════════════════════
# CONFIGURATION
# ════════════════════════════════════════════════════════════════
CONFIG_FILE = "telegram_config.json"
POLL_INTERVAL_SEC = 1.0  # Check frequency in seconds


def load_config() -> Dict[str, Any]:
    """Load or create configuration file with Custom Trades support."""
    default = {
        "bot_token": "YOUR_BOT_TOKEN_HERE",
        "chat_id": "YOUR_CHAT_ID_HERE",
        "track_algo_trades": True,
        "track_custom_trades": True,
        "algo_magic_number": 123456
    }
    try:
        with open(CONFIG_FILE, "r") as f:
            cfg = json.load(f)
            # Ensure defaults for new fields if file already existed
            if "track_algo_trades" not in cfg:
                cfg["track_algo_trades"] = True
            if "track_custom_trades" not in cfg:
                cfg["track_custom_trades"] = True
            if "algo_magic_number" not in cfg:
                cfg["algo_magic_number"] = 123456
            return cfg
    except FileNotFoundError:
        with open(CONFIG_FILE, "w") as f:
            json.dump(default, f, indent=4)
        logger.warning(f"Created default {CONFIG_FILE}. Please fill in your Bot Token and Chat ID!")
        return default


def get_trade_identity(magic: int, comment: str, algo_magic: int) -> Tuple[str, str, str]:
    """
    Returns (type_category, title_label, subtitle_tag)
    Categories: 'ALGO', 'MANUAL', 'CUSTOM'
    """
    comment = comment or ""
    if magic == algo_magic:
        session_tag = "⚡ BulletZone Setup"
        if "LON" in comment:
            session_tag = "🏰 London Session"
        elif "NYA" in comment:
            session_tag = "🗽 NY AM Session"
        elif "NYP" in comment:
            session_tag = "🌆 NY PM Session"
        elif "ASI" in comment:
            session_tag = "🌏 Asia Session"
        return "ALGO", "⚡ BulletZone FIB", session_tag
    elif magic == 0:
        source = comment if comment else "Phone / Terminal"
        return "MANUAL", "👤 Manual Trade", f"📱 {source}"
    else:
        source = comment if comment else f"Magic #{magic}"
        return "CUSTOM", f"🧩 Custom Trade (#{magic})", f"⚙️ {source}"


class TelegramAestheticBot:
    """Minimalist & Aesthetic Telegram Notifier for MT5 Trades (Algo + Custom)."""

    def __init__(self, token: str, chat_id: str, algo_magic: int):
        self.token = token
        self.chat_id = chat_id
        self.algo_magic = algo_magic
        self.base_url = f"https://api.telegram.org/bot{token}"
        self.tracked_positions: Dict[int, Dict[str, Any]] = {}

    def send_text(self, text: str) -> bool:
        """Send HTML formatted message."""
        try:
            url = f"{self.base_url}/sendMessage"
            payload = {
                "chat_id": self.chat_id,
                "text": text,
                "parse_mode": "HTML",
                "disable_web_page_preview": True
            }
            res = requests.post(url, json=payload, timeout=8)
            return res.status_code == 200
        except Exception as e:
            logger.error(f"Telegram send_text failed: {e}")
            return False

    def notify_entry(self, pos: Any):
        """Format and send aesthetic Entry notification for Algo or Custom trade."""
        ticket = pos.ticket
        sym = pos.symbol
        is_buy = (pos.type == mt5.ORDER_TYPE_BUY)
        dir_emoji = "🟢" if is_buy else "🔴"
        dir_text = "BUY / LONG" if is_buy else "SELL / SHORT"

        # Determine points & digits
        info = mt5.symbol_info(sym)
        digits = info.digits if info else 2
        pt = info.point if info else 0.01

        open_price = pos.price_open
        sl = pos.sl
        tp = pos.tp

        risk_pts = abs(open_price - sl) / pt if sl > 0 else 0.0
        rew_pts = abs(tp - open_price) / pt if tp > 0 else 0.0
        rr = (rew_pts / risk_pts) if risk_pts > 0 else 0.0

        sl_str = f"{sl:.{digits}f} <i>({risk_pts:.1f} pts)</i>" if sl > 0 else "None"
        tp_str = f"{tp:.{digits}f} <i>({rew_pts:.1f} pts)</i>" if tp > 0 else "Open Target"
        rr_str = f"1:{rr:.1f}" if rr > 0 else "Open"

        # Trade classification (Algo vs Manual vs Custom)
        cat, label, tag = get_trade_identity(pos.magic, pos.comment, self.algo_magic)
        badge = "⚡️ GreenArc BulletZone Execution" if cat == "ALGO" else "👤 Discretionary / Custom Trade"

        card = (
            f"{dir_emoji} <b>{dir_text}</b>  |  <b>#{sym}</b>\n"
            f"━━━━━━━━━━━━━━━━━━━━\n"
            f"▫️ <b>Type:</b> {label}\n"
            f"▫️ <b>Source:</b> {tag}\n"
            f"▫️ <b>Entry Price:</b> {open_price:.{digits}f}\n"
            f"▫️ <b>Stop Loss:</b> {sl_str}\n"
            f"▫️ <b>Take Profit:</b> {tp_str}\n"
            f"▫️ <b>Risk/Reward:</b> {rr_str}\n"
            f"▫️ <b>Volume:</b> {pos.volume:.2f} Lots\n"
            f"▫️ <b>Ticket:</b> #{ticket}\n"
            f"▫️ <b>Time:</b> {datetime.fromtimestamp(pos.time).strftime('%Y-%m-%d %H:%M:%S')}\n"
            f"━━━━━━━━━━━━━━━━━━━━\n"
            f"<i>{badge}</i>"
        )
        self.send_text(card)
        logger.info(f"Entry alert sent for #{ticket} ({sym} {dir_text} | {label})")

    def notify_modify(self, pos: Any, old_sl: float, old_tp: float, mod_type: str, saved: Dict[str, Any]):
        """Format and send aesthetic SL/TP Modification notification."""
        sym = pos.symbol
        is_buy = (pos.type == mt5.ORDER_TYPE_BUY)
        dir_text = "LONG" if is_buy else "SHORT"

        info = mt5.symbol_info(sym)
        digits = info.digits if info else 2

        icon = "⚖️" if mod_type == "BE" else ("📈" if mod_type == "TRAIL" else "⚙️")
        title = "BREAKEVEN SECURED" if mod_type == "BE" else ("TRAILING STOP UPDATED" if mod_type == "TRAIL" else "TRADE MODIFIED")

        cur_price = pos.price_current
        trade_label = saved.get("label", "Trade")

        card = (
            f"{icon} <b>{title}</b>  |  <b>#{sym} [{dir_text}]</b>\n"
            f"━━━━━━━━━━━━━━━━━━━━\n"
            f"▫️ <b>Origin:</b> {trade_label}\n"
            f"▫️ <b>Ticket:</b> #{pos.ticket}\n"
            f"▫️ <b>Old SL:</b> {old_sl:.{digits}f} ➔ <b>New SL:</b> <b>{pos.sl:.{digits}f}</b>\n"
            f"▫️ <b>Target TP:</b> {pos.tp:.{digits}f}\n"
            f"▫️ <b>Market Price:</b> {cur_price:.{digits}f}\n"
            f"▫️ <b>Time:</b> {datetime.now().strftime('%H:%M:%S')}\n"
            f"━━━━━━━━━━━━━━━━━━━━\n"
            f"🔒 <i>{'Position is now completely risk-free' if mod_type == 'BE' else 'Active stop protection updated'}</i>"
        )
        self.send_text(card)
        logger.info(f"Modification alert sent for #{pos.ticket} [{mod_type}]")

    def notify_exit(self, saved_pos: Dict[str, Any], close_price: float, profit: float, reason: str):
        """Format and send aesthetic Exit notification."""
        sym = saved_pos["symbol"]
        is_buy = saved_pos["is_buy"]
        dir_text = "LONG" if is_buy else "SHORT"

        info = mt5.symbol_info(sym)
        digits = info.digits if info else 2
        pt = info.point if info else 0.01

        diff = (close_price - saved_pos["price_open"]) if is_buy else (saved_pos["price_open"] - close_price)
        diff_pts = diff / pt if pt > 0 else 0.0

        is_win = (profit >= 0.0)
        res_emoji = "🎯" if is_win else "🚨"
        res_label = "TAKE PROFIT REACHED" if is_win else "STOP LOSS HIT"
        if reason == "BE":
            res_label = "BREAKEVEN EXIT"
        elif reason == "CLOSED":
            res_label = "POSITION CLOSED"

        trade_label = saved_pos.get("label", "Trade")
        badge = "Target secured • Clean execution" if is_win else "Risk defined • Onto next setup"

        card = (
            f"{res_emoji} <b>{res_label}</b>  |  <b>#{sym} {dir_text}</b>\n"
            f"━━━━━━━━━━━━━━━━━━━━\n"
            f"▫️ <b>Origin:</b> {trade_label}\n"
            f"▫️ <b>Outcome:</b> {'Win ✅' if is_win else 'Loss 🛑'}\n"
            f"▫️ <b>Entry:</b> {saved_pos['price_open']:.{digits}f} ➔ <b>Exit:</b> {close_price:.{digits}f}\n"
            f"▫️ <b>Difference:</b> {diff_pts:+.1f} pts\n"
            f"▫️ <b>Net P/L:</b> <b>{'+' if is_win else '-'}${abs(profit):.2f}</b>\n"
            f"▫️ <b>Volume:</b> {saved_pos['volume']:.2f} Lots\n"
            f"▫️ <b>Ticket:</b> #{saved_pos['ticket']}\n"
            f"▫️ <b>Close Time:</b> {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}\n"
            f"━━━━━━━━━━━━━━━━━━━━\n"
            f"{'💰' if is_win else '🛡️'} <i>{badge}</i>"
        )
        self.send_text(card)
        logger.info(f"Exit alert sent for #{saved_pos['ticket']} (Net: ${profit:.2f})")


def run_standalone_bot():
    """Main loop connecting to MT5 and tracking trades (Algo + Custom)."""
    cfg = load_config()
    token = cfg.get("bot_token", "")
    chat_id = cfg.get("chat_id", "")
    track_algo = cfg.get("track_algo_trades", True)
    track_custom = cfg.get("track_custom_trades", True)
    algo_magic = cfg.get("algo_magic_number", 123456)

    if not token or token == "YOUR_BOT_TOKEN_HERE":
        logger.error("Please configure bot_token and chat_id in telegram_config.json")
        return

    logger.info("Initializing MetaTrader 5 connection...")
    if not mt5.initialize():
        logger.error(f"MT5 initialize failed: {mt5.last_error()}")
        return

    acc = mt5.account_info()
    if acc:
        logger.info(f"✅ Connected to MT5 Account: {acc.login} ({acc.server})")
    else:
        logger.info("✅ Connected to MT5 Terminal")

    bot = TelegramAestheticBot(token, chat_id, algo_magic)

    def should_track(magic: int) -> bool:
        """Filter trades based on config."""
        if magic == algo_magic:
            return track_algo
        else:
            return track_custom

    # Initial scan of existing positions so we don't spam past trades on start
    existing = mt5.positions_get() or ()
    for p in existing:
        if not should_track(p.magic):
            continue
        cat, label, tag = get_trade_identity(p.magic, p.comment, algo_magic)
        bot.tracked_positions[p.ticket] = {
            "ticket": p.ticket,
            "symbol": p.symbol,
            "is_buy": (p.type == mt5.ORDER_TYPE_BUY),
            "price_open": p.price_open,
            "sl": p.sl,
            "tp": p.tp,
            "volume": p.volume,
            "time": p.time,
            "magic": p.magic,
            "comment": p.comment or "",
            "label": label
        }

    logger.info(f"Tracking {len(bot.tracked_positions)} existing open positions.")
    logger.info(f"Filters Active: Algo Trades={track_algo} (Magic {algo_magic}) | Custom/Manual Trades={track_custom}")
    logger.info("Ready! Waiting for trades...")

    # Startup greeting card
    mode_text = []
    if track_algo:
        mode_text.append(f"Algo (#{algo_magic})")
    if track_custom:
        mode_text.append("Manual & Custom Trades")

    bot.send_text(
        "✨ <b>GREENARC TELEGRAM ASSISTANT ONLINE</b>\n"
        "━━━━━━━━━━━━━━━━━━━━\n"
        f"▫️ <b>Monitoring:</b> {', '.join(mode_text)}\n"
        f"▫️ <b>Live Account:</b> {acc.login if acc else 'MT5'}\n"
        f"▫️ <b>Status:</b> Ready for Signals 🚀\n"
        "━━━━━━━━━━━━━━━━━━━━\n"
        "⚡️ <i>Connected to MetaTrader 5</i>"
    )

    try:
        while True:
            time.sleep(POLL_INTERVAL_SEC)
            current_positions = mt5.positions_get() or ()
            active_dict = {}

            # 1. Check for New Trades & SL/TP Changes
            for p in current_positions:
                if not should_track(p.magic):
                    continue

                active_dict[p.ticket] = p

                if p.ticket not in bot.tracked_positions:
                    # New position opened!
                    cat, label, tag = get_trade_identity(p.magic, p.comment, algo_magic)
                    bot.notify_entry(p)
                    bot.tracked_positions[p.ticket] = {
                        "ticket": p.ticket,
                        "symbol": p.symbol,
                        "is_buy": (p.type == mt5.ORDER_TYPE_BUY),
                        "price_open": p.price_open,
                        "sl": p.sl,
                        "tp": p.tp,
                        "volume": p.volume,
                        "time": p.time,
                        "magic": p.magic,
                        "comment": p.comment or "",
                        "label": label
                    }
                else:
                    # Existing position: check if SL or TP moved
                    saved = bot.tracked_positions[p.ticket]
                    old_sl = saved["sl"]
                    old_tp = saved["tp"]

                    info = mt5.symbol_info(p.symbol)
                    pt = info.point if info else 0.01

                    if abs(p.sl - old_sl) > pt * 0.5 or abs(p.tp - old_tp) > pt * 0.5:
                        mod_type = "MOD"
                        # Breakeven check
                        if abs(p.sl - saved["price_open"]) <= pt * 20.0 and p.sl != 0:
                            mod_type = "BE"
                        # Trailing check
                        elif (saved["is_buy"] and p.sl > old_sl and p.sl > saved["price_open"]) or \
                             (not saved["is_buy"] and p.sl < old_sl and p.sl < saved["price_open"] and old_sl != 0):
                            mod_type = "TRAIL"

                        bot.notify_modify(p, old_sl, old_tp, mod_type, saved)
                        saved["sl"] = p.sl
                        saved["tp"] = p.tp

            # 2. Check for Exits (Positions closed)
            tracked_tickets = list(bot.tracked_positions.keys())
            for ticket in tracked_tickets:
                if ticket not in active_dict:
                    # Position has closed! Look up history deal
                    saved_pos = bot.tracked_positions[ticket]
                    deals = mt5.history_deals_get(position=ticket) or ()

                    close_price = saved_pos["price_open"]
                    profit = 0.0
                    reason = "CLOSED"

                    for d in reversed(deals):
                        if d.entry in (mt5.DEAL_ENTRY_OUT, mt5.DEAL_ENTRY_INOUT, mt5.DEAL_ENTRY_OUT_BY):
                            close_price = d.price
                            profit = d.profit + d.swap + d.commission
                            if d.reason == mt5.DEAL_REASON_SL:
                                pt = (mt5.symbol_info(saved_pos["symbol"]).point
                                      if mt5.symbol_info(saved_pos["symbol"]) else 0.01)
                                if abs(close_price - saved_pos["price_open"]) <= pt * 20.0:
                                    reason = "BE"
                                else:
                                    reason = "SL"
                            elif d.reason == mt5.DEAL_REASON_TP:
                                reason = "TP"
                            break

                    bot.notify_exit(saved_pos, close_price, profit, reason)
                    del bot.tracked_positions[ticket]

    except KeyboardInterrupt:
        logger.info("Bot stopped by user.")
    finally:
        mt5.shutdown()


if __name__ == "__main__":
    run_standalone_bot()
