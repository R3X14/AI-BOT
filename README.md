# 🤖 GreenArc Telegram Bot - Quick Start Guide

## 📁 Folder Structure
```
D:\CC\telegram_bot\
├── setup.bat                      ← Run this FIRST
├── run_bot.bat                    ← Run this to START the bot
├── standalone_telegram_bot.py     ← Main bot script
├── telegram_config.json           ← Your credentials (auto-created)
├── requirements.txt               ← Python dependencies
└── TELEGRAM_SETUP.md              ← Detailed documentation
```

---

## ⚡ Quick Setup (3 Steps Only!)

### Step 1: Get Your Telegram Credentials

#### 1.1 Create a Bot
1. Open Telegram app
2. Search for: **@BotFather**
3. Send: `/start`
4. Send: `/newbot`
5. Choose a name: `GreenArc BZ Bot`
6. Choose username: `greenarcbz_yourname_bot`
7. **Copy the Bot Token** (looks like: `123456789:ABCdefGHIjklMNOpqrsTUVwxyz`)

#### 1.2 Get Your Chat ID
1. Search for: **@userinfobot** in Telegram
2. Send any message
3. **Copy your Chat ID** (a number like: `987654321`)

---

### Step 2: Install & Configure

1. **Double-click `setup.bat`**
   - This will install all Python dependencies
   - Create `telegram_config.json` file

2. **Edit `telegram_config.json`** with Notepad:
   ```json
   {
       "bot_token": "123456789:ABCdefGHIjklMNOpqrsTUVwxyz",
       "chat_id": "987654321"
   }
   ```
   Replace with YOUR actual bot token and chat ID!

---

### Step 3: Run the Bot

**Double-click `run_bot.bat`**

You should see:
```
========================================
GreenArc Telegram Bot Started
========================================

Press Ctrl+C to stop the bot

Initializing MetaTrader 5 connection...
✅ Connected to MT5 Account: 12345 (Server-Name)
Tracking 0 existing open positions (Magic: 123456)
Ready! Waiting for new BulletZone trades...
```

**IMPORTANT**: Keep this window open while trading! Minimize it if you want.

---

## 🎯 How It Works

1. Bot connects to your **MetaTrader 5** automatically
2. Monitors:
   - ⚡ **Algo Trades** (BulletZone Strategy with Magic Number 123456)
   - 👤 **Custom & Manual Trades** (Phone trades, desktop manual orders, or other custom EAs)
3. When trade opens → Sends **Entry Card** to Telegram
4. When SL/TP moves → Sends **Update Alert** to Telegram
5. When trade closes → Sends **Exit Card** with Net P/L to Telegram

---

## 🔧 Configuration Options (telegram_config.json)

You can toggle features directly in `telegram_config.json`:

```json
{
    "bot_token": "YOUR_TOKEN",
    "chat_id": "YOUR_CHAT_ID",
    "track_algo_trades": true,
    "track_custom_trades": true,
    "algo_magic_number": 123456
}
```

- `"track_algo_trades"`: Set `true` to track your BulletZone EA.
- `"track_custom_trades"`: Set `true` to track all your manual and custom trades!

---

## 📸 Sample Notifications

### Algo Trade Entry (BulletZone)
```
🟢 BUY / LONG  |  #XAUUSD
━━━━━━━━━━━━━━━━━━━━
▫️ Type: ⚡ BulletZone FIB
▫️ Source: 🏰 London Session
▫️ Entry Price: 2650.50
▫️ Stop Loss: 2645.00 (5.5 pts)
▫️ Take Profit: 2660.00 (9.5 pts)
▫️ Risk/Reward: 1:1.7
▫️ Volume: 0.50 Lots
▫️ Ticket: #123456
━━━━━━━━━━━━━━━━━━━━
⚡️ GreenArc BulletZone Execution
```

### Custom / Manual Trade Entry
```
🟢 BUY / LONG  |  #XAUUSD
━━━━━━━━━━━━━━━━━━━━
▫️ Type: 👤 Manual Trade
▫️ Source: 📱 Phone / Terminal
▫️ Entry Price: 2652.10
▫️ Stop Loss: 2645.00 (7.1 pts)
▫️ Take Profit: 2666.30 (14.2 pts)
▫️ Risk/Reward: 1:2.0
▫️ Volume: 0.20 Lots
▫️ Ticket: #891234
━━━━━━━━━━━━━━━━━━━━
👤 Discretionary / Custom Trade
```
▫️ Time: 2026-11-28 15:30:45
━━━━━━━━━━━━━━━━━━━━
⚡️ GreenArc BulletZone Execution
```

### Breakeven Alert
```
⚖️ BREAKEVEN SECURED  |  #XAUUSD [LONG]
━━━━━━━━━━━━━━━━━━━━
▫️ Ticket: #123456
▫️ Old SL: 2645.00 ➔ New SL: 2650.50
▫️ Target TP: 2660.00
▫️ Market Price: 2655.80
▫️ Time: 15:35:20
━━━━━━━━━━━━━━━━━━━━
🔒 Position is now completely risk-free
```

### Trade Exit
```
🎯 TAKE PROFIT REACHED  |  #XAUUSD LONG
━━━━━━━━━━━━━━━━━━━━
▫️ Outcome: Win ✅
▫️ Entry: 2650.50 ➔ Exit: 2660.00
▫️ Difference: +9.5 pts
▫️ Net P/L: +$95.00
▫️ Volume: 0.50 Lots
▫️ Ticket: #123456
▫️ Close Time: 2026-11-28 15:45:30
━━━━━━━━━━━━━━━━━━━━
💰 Target secured • Clean execution
```

---

## ❓ Troubleshooting

### "MT5 initialize failed"
- **Solution**: Make sure MetaTrader 5 is **running** before starting the bot
- Restart MT5 and try again

### "Bot token or chat ID incorrect"
- **Solution**: Double-check `telegram_config.json`
- Make sure no extra spaces in token/chat ID
- Token should be exact copy from @BotFather

### "No notifications appearing"
- **Check 1**: Bot window shows "Ready! Waiting for trades..."?
- **Check 2**: Your EA magic number = `123456`?
- **Check 3**: Try opening a manual trade to test
- **Check 4**: Send `/start` to your bot on Telegram first

### Bot stops working
- **Solution**: Just double-click `run_bot.bat` again
- Bot will reconnect automatically

---

## 🚀 Advanced Usage

### Track Different Magic Number
Edit line 20 in `standalone_telegram_bot.py`:
```python
TARGET_MAGIC = 999999  # Your EA's magic number
```

### Track ALL Trades (Any EA)
```python
TARGET_MAGIC = 0  # 0 means track everything
```

### Faster Notifications
```python
POLL_INTERVAL_SEC = 0.5  # Check every 0.5 seconds
```

---

## 📌 Important Notes

1. **Bot must run while you trade**
   - Start it before trading session
   - Minimize the window (don't close!)

2. **No changes needed in your strategy EA**
   - Your main EA file stays 100% untouched
   - Bot reads trades directly from MT5

3. **Works with ANY broker**
   - As long as MT5 is running
   - No special setup needed

4. **100% Private**
   - Bot only sends to YOUR Telegram
   - No data sent anywhere else

---

## 🆘 Need Help?

1. Check `TELEGRAM_SETUP.md` for detailed guide
2. Make sure Python 3.8+ is installed
3. Make sure MT5 is running
4. Test bot token with `/getMe` on Telegram

---

## ✅ Verification Checklist

- [ ] Python installed (`python --version`)
- [ ] Ran `setup.bat` successfully
- [ ] Created bot via @BotFather
- [ ] Got chat ID from @userinfobot
- [ ] Edited `telegram_config.json` with real credentials
- [ ] MetaTrader 5 is running
- [ ] Strategy EA is active on chart
- [ ] Ran `run_bot.bat` - shows "Ready! Waiting for trades..."
- [ ] Received "ASSISTANT ONLINE" message on Telegram

If all checked ✅ → You're ready to trade with Telegram notifications! 🎉

---

**Made with 💚 by GreenArc Commune**
