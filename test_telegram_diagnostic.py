import json
import os
import requests
import MetaTrader5 as mt5

config_path = os.path.join(os.path.dirname(__file__), "telegram_config.json")
print("Reading config from:", config_path)

if not os.path.exists(config_path):
    print("ERROR: telegram_config.json not found!")
    exit(1)

with open(config_path, "r") as f:
    cfg = json.load(f)

token = cfg.get("bot_token", "").strip()
chat_id = str(cfg.get("chat_id", "")).strip()

print(f"Config chat_id: {chat_id}")
print(f"Token length: {len(token)}")

base_url = f"https://api.telegram.org/bot{token}"

# 1. Test getMe
print("\n--- 1. Testing getMe ---")
try:
    r = requests.get(f"{base_url}/getMe", timeout=10)
    print("Status:", r.status_code)
    me_data = r.json()
    print("Response:", me_data)
    if me_data.get("ok"):
        bot_info = me_data.get("result", {})
        print(f"Bot Name: {bot_info.get('first_name')}")
        print(f"Bot Username: @{bot_info.get('username')}")
except Exception as e:
    print("getMe Error:", e)

# 2. Test getUpdates (to see recent chats/channels the bot sees)
print("\n--- 2. Testing getUpdates ---")
try:
    r = requests.get(f"{base_url}/getUpdates", timeout=10)
    print("Status:", r.status_code)
    updates_data = r.json()
    print("Response ok:", updates_data.get("ok"))
    results = updates_data.get("result", [])
    print(f"Number of updates found: {len(results)}")
    chats_seen = {}
    for u in results:
        msg = u.get("message") or u.get("channel_post") or u.get("my_chat_member")
        if msg and "chat" in msg:
            c = msg["chat"]
            cid = c.get("id")
            ctype = c.get("type")
            ctitle = c.get("title") or c.get("username") or c.get("first_name")
            chats_seen[cid] = f"Type: {ctype}, Title/User: {ctitle}"
    print("Discovered Chats from getUpdates:")
    for cid, info in chats_seen.items():
        print(f"  ID: {cid} -> {info}")
except Exception as e:
    print("getUpdates Error:", e)

# 3. Test sending a message to the configured chat_id
print(f"\n--- 3. Testing sendMessage to configured chat_id ({chat_id}) ---")
try:
    test_msg = "🔍 <b>GreenArc Diagnostic Test Message</b>\nIf you see this, the bot token and chat_id are working!"
    r = requests.post(
        f"{base_url}/sendMessage",
        json={"chat_id": chat_id, "text": test_msg, "parse_mode": "HTML"},
        timeout=10
    )
    print("Status:", r.status_code)
    print("Response:", r.text)
except Exception as e:
    print("sendMessage Error:", e)

# 4. Check MT5 status
print("\n--- 4. Testing MT5 Connection ---")
try:
    if not mt5.initialize():
        print("MT5 initialize failed:", mt5.last_error())
    else:
        acc = mt5.account_info()
        if acc:
            print(f"Connected to MT5 Login: {acc.login}, Server: {acc.server}, Name: {acc.name}")
        positions = mt5.positions_get()
        print(f"Open positions count: {len(positions) if positions else 0}")
        if positions:
            for p in positions:
                print(f"  Pos #{p.ticket}: {p.symbol} {p.type} magic={p.magic} vol={p.volume} comment='{p.comment}'")
        orders = mt5.orders_get()
        print(f"Pending orders count: {len(orders) if orders else 0}")
        mt5.shutdown()
except Exception as e:
    print("MT5 check error:", e)
