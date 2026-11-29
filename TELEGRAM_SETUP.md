# 🚀 GreenArc BZ Telegram Notifier Setup Guide

## 📋 Overview

Beautiful, minimalist trade notifications for your GreenArc BulletZone EA. Get real-time alerts for:
- ✅ Trade entries with risk/reward ratio
- ✅ Trade exits with P/L
- ✅ SL/TP updates (Breakeven, Trailing)
- ✅ Session events
- ✅ Chart screenshots
- ✅ Error alerts

---

## 🔧 Setup Instructions

### Step 1: Create Telegram Bot

1. Open Telegram and search for **@BotFather**
2. Send `/start` command
3. Send `/newbot` command
4. Follow instructions:
   - Enter bot name: `GreenArc BZ Notifier`
   - Enter bot username: `greenarcbz_bot` (or any unique name)
5. **Copy the Bot Token** (looks like: `123456789:ABCDEFGHIJKLMNOPQRSTUVWxyz`)

### Step 2: Get Your Chat ID

1. Open Telegram and search for **@userinfobot**
2. Send any message
3. Bot will reply with your **Chat ID** (a number like: 123456789)

### Step 3: Configure Python

#### Install Python Dependencies

```bash
pip install -r requirements.txt
```

#### Create telegram_config.json

Create a file named `telegram_config.json` in the same folder as the Python scripts:

```json
{
    "bot_token": "YOUR_BOT_TOKEN_HERE",
    "chat_id": "YOUR_CHAT_ID_HERE"
}
```

Replace:
- `YOUR_BOT_TOKEN_HERE` with your bot token from Step 1
- `YOUR_CHAT_ID_HERE` with your chat ID from Step 2

**Example:**
```json
{
    "bot_token": "123456789:ABCDEFGHIJKLMNOPQRSTUVWxyz",
    "chat_id": "987654321"
}
```

### Step 4: Configure MQL5 EA

#### Add Bridge to Your EA

Add this line near the top of your main EA file (after includes):

```mql5
#include "GreenArcBZTelegramBridge.mqh"
```

#### Initialize in OnInit()

Add this in your `OnInit()` function:

```mql5
// Initialize Telegram Bridge
if(!InitTelegramBridge())
{
   Print("Warning: Telegram Bridge failed to initialize");
}
```

#### Clean up in OnDeinit()

Add this in your `OnDeinit()` function:

```mql5
// Send shutdown notification
SendShutdownNotification();
```

#### Send Notifications When Trades Execute

**After placing a BUY order** (in `PlaceBuyOrder()` function):
```mql5
if(trade.Buy(...))
{
   // ... existing code ...
   
   TelegramNotifyEntry(trade.ResultOrder(), 1, entryPrice, sl, tp, lots, g_SessionID);
}
```

**After placing a SELL order** (in `PlaceSellOrder()` function):
```mql5
if(trade.Sell(...))
{
   // ... existing code ...
   
   TelegramNotifyEntry(trade.ResultOrder(), -1, entryPrice, sl, tp, lots, g_SessionID);
}
```

**When position closes**:
```mql5
// Calculate P/L
double pl = (direction > 0) ? 
   (closePrice - entryPrice) * lots * 100000 :
   (entryPrice - closePrice) * lots * 100000;

TelegramNotifyExit(ticket, direction, entryPrice, closePrice, pl, lots, sessionName, "TP");
```

---

## 🎯 Usage

### Start the Telegram Watcher

```bash
python telegram_watcher.py
```

You should see:
```
============================================================
🤖 GreenArc BZ Telegram Watcher
============================================================
📋 Loading configuration...
🔗 Connecting to Telegram...
✅ Telegram connected successfully
📂 Watching: C:\Users\...\telegram_data
✅ Watcher started! Waiting for trade notifications...
💡 Press Ctrl+C to stop
============================================================
```

### Run Your EA

1. Load your EA in MetaTrader 5
2. Set `InpEnableTelegramBridge = true`
3. Start trading
4. Watch notifications appear in Telegram! 📱

---

## 📱 Sample Notifications

### Trade Entry
```
🟢 LONG 🏰

📈 XAUUSD | London Session
━━━━━━━━━━━━━━━━━━━━

🔹 Entry: 2650.50
🔹 SL: 2645.00 (Risk: 5.5 pts)
🔹 TP: 2660.00 (Reward: 9.5 pts)

💰 R:R: 1:1.73
📊 Size: 0.50 lots

🆔 LON_20261128_1530
⏰ 2026-11-28 15:30:45
```

### Trade Exit
```
🟢 LONG CLOSED 🏰

📈 XAUUSD | London
━━━━━━━━━━━━━━━━━━━━

🔹 Entry: 2650.50
🔹 Exit: 2660.00 🎯 Take Profit

💵 P/L: 💰 $95.00 (+0.19%)
📊 Position: 0.50 lots

⏰ 2026-11-28 15:45:30
```

### SL Update
```
⚖️ TRADE UPDATE

📈 XAUUSD
🎫 Ticket: #123456
📝 Type: Breakeven
━━━━━━━━━━━━━━━━━━━━

🔹 SL: 2645.00 → 2650.50
🔹 TP: 2660.00 → 2660.00

⏰ 2026-11-28 15:35:20
```

---

## 🎨 Customization

### In telegram_notifier.py

#### Change Emojis
```python
self.session_emojis = {
    "Asia": "🌏",      # Change to any emoji
    "London": "🏰",
    "NY AM": "🗽",
    "NY PM": "🌆"
}
```

#### Enable/Disable Features
```python
# In TelegramNotifier methods, modify checks:
if screenshot_path and os.path.exists(screenshot_path):
    # Screenshot sending can be conditional
```

#### Change Message Format
Edit the message creation strings in:
- `notify_entry()` - Entry message format
- `notify_exit()` - Exit message format
- `notify_update()` - Update message format

---

## 🐛 Troubleshooting

### "Telegram connection failed"

**Problem**: Bot token or chat ID is wrong

**Solution**:
1. Double-check your bot token and chat ID in `telegram_config.json`
2. Test your bot: Send a message to your bot on Telegram
3. Make sure the bot token is **exactly** correct (copy-paste recommended)

### "No notifications appearing"

**Problem**: EA not sending data or watcher not running

**Solution**:
1. Check that `InpEnableTelegramBridge = true` in EA
2. Check that `telegram_watcher.py` is running
3. Check MetaTrader 5 journal for errors
4. Verify `telegram_data` folder exists: `Terminal Data Path\MQL5\Files\telegram_data`

### "Screenshots not sending"

**Problem**: Permission or path issue

**Solution**:
1. Set `InpTelegramScreenshots = true` in EA
2. Check that MetaTrader can write to Files folder
3. Verify folder permissions

### "Module not found" error

**Problem**: Python dependencies not installed

**Solution**:
```bash
pip install -r requirements.txt
```

---

## 📊 File Structure

```
D:\CC\
├── GreenArcBZMasterFIB_v3_backup.mq5    # Main EA (add bridge here)
├── GreenArcBZTelegramBridge.mqh         # MQL5 bridge (include in EA)
├── telegram_notifier.py                 # Python notifier class
├── telegram_watcher.py                  # Watcher script (run this)
├── telegram_config.json                 # Your credentials (create this)
└── requirements.txt                     # Python dependencies
```

---

## 🚀 Advanced Usage

### Custom Notifications

Send custom messages from your EA:

```mql5
// In your EA
string customMessage = "📌 Manual note: Price rejected at 2650";
// You can extend TelegramNotifyError for custom messages
TelegramNotifyError(customMessage, 0);
```

### Monitor Multiple EAs

Create separate bot tokens and chat IDs for different EAs:

```json
{
    "bot_token": "123456789:ABCDEFGHIJKLMNOPQRSTUVWxyz",
    "chat_id": "987654321"
}
```

### Scheduled Messages

Extend `telegram_watcher.py` to send daily reports:

```python
def send_daily_report():
    # Calculate daily stats
    # Send summary to Telegram
    pass
```

---

## 📞 Support

### Common Issues

| Issue | Solution |
|-------|----------|
| Bot not responding | Check token in config |
| No screenshots | Enable `InpTelegramScreenshots = true` |
| Slow notifications | Check internet connection |
| File not found | Verify MT5 Files folder path |

### Debug Mode

Enable debug logging in `telegram_watcher.py`:

```python
logging.basicConfig(level=logging.DEBUG)
```

---

## ✅ Verification Checklist

- [ ] Bot token created via @BotFather
- [ ] Chat ID obtained via @userinfobot
- [ ] `telegram_config.json` created with credentials
- [ ] Python dependencies installed: `pip install -r requirements.txt`
- [ ] `GreenArcBZTelegramBridge.mqh` added to EA
- [ ] `InitTelegramBridge()` called in `OnInit()`
- [ ] `InpEnableTelegramBridge = true` in EA settings
- [ ] `telegram_watcher.py` running in background
- [ ] Test message received in Telegram from watcher
- [ ] Trade entry notification received successfully

---

## 🎊 Ready to Trade!

Once verified, you're all set! Your trades will now send beautiful notifications to Telegram.

**Key Features:**
- 🎨 Aesthetic, minimal design
- 📸 Chart screenshots on entry/exit
- ⚡ Real-time updates
- 💰 P/L tracking
- 📊 R:R calculations
- 🔔 Multiple notification types

Happy trading! 🚀
