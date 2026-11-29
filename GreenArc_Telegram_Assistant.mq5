//+------------------------------------------------------------------+
//|                                  GreenArc_Telegram_Assistant.mq5 |
//|                       © GreenArcCommune - BulletZone Assistant   |
//|                                     https://www.greenarccommune.com|
//+------------------------------------------------------------------+
#property copyright "© GreenArcCommune"
#property link      "https://www.greenarccommune.com"
#property version   "3.00"
#property description "Standalone Minimalist Telegram Bot for BulletZone Trades"
#property strict

// ════════════════════════════════════════════════════════════════
// INPUT PARAMETERS
// ════════════════════════════════════════════════════════════════
input group "╔════ TELEGRAM CREDENTIALS ════╗"
input string InpBotToken            = "YOUR_BOT_TOKEN_HERE";   // Telegram Bot Token (from @BotFather)
input string InpChatID              = "YOUR_CHAT_ID_HERE";    // Telegram Chat ID (from @userinfobot)
input bool   InpEnableTelegram      = true;                   // Master Enable Telegram Bot
input bool   InpSendStartupMsg      = true;                   // Send 'Online' greeting on start

input group "╔════ TRADE FILTERING ════╗"
input bool   InpTrackAlgoTrades     = true;                   // Track BulletZone Algo Trades
input int    InpMagicNumber         = 123456;                 // Strategy Magic Number
input bool   InpTrackCustomTrades   = true;                   // Track Manual / Custom trades (Discretionary/Other EAs)
input bool   InpOnlyCurrentSymbol   = true;                   // Track only current chart symbol
input string InpStrategyName        = "BulletZone FIB";       // Strategy signature label

input group "╔════ SCREENSHOTS (AESTHETIC) ════╗"
input bool   InpSendScreenshots     = true;                   // Capture & send HD chart screenshot
input int    InpScreenWidth         = 1600;                   // Screenshot width (pixels)
input int    InpScreenHeight        = 900;                    // Screenshot height (pixels)

input group "╔════ NOTIFICATION TRIGGERS ════╗"
input bool   InpNotifyEntry         = true;                   // Alert on New Trade Entry (Photo + Card)
input bool   InpNotifyExit          = true;                   // Alert on Trade Closed (Photo + Card)
input bool   InpNotifyBreakeven     = true;                   // Alert on Stop-Loss moved to Breakeven (Text)
input bool   InpNotifyTrailing      = true;                   // Alert on Stop-Loss Trailed (Text)
input bool   InpNotifyModify        = true;                   // Alert on Manual SL / TP Changes (Text)

//--- INTERNAL POSITION STRUCTURE --------------------------------------
struct TrackedTrade
{
   ulong    ticket;           // Position ticket
   long     type;             // POSITION_TYPE_BUY or POSITION_TYPE_SELL
   double   lots;             // Volume
   double   openPrice;        // Entry price
   double   sl;               // Stop Loss
   double   tp;               // Take Profit
   string   symbol;           // Symbol
   string   comment;          // Position comment (contains session ID)
   long     magic;            // Position magic
   datetime openTime;         // Open time
   bool     entryAlertSent;   // Entry alert flag
   string   tradeLabel;       // e.g. "BulletZone FIB" or "Manual Trade"
   string   sourceTag;        // e.g. "London Session" or "Phone/Terminal"
};

TrackedTrade g_TrackedTrades[];
int          g_Digits = 2;
double       g_Point  = 0.01;

//+------------------------------------------------------------------+
//| Escape special characters for Telegram JSON payload               |
//+------------------------------------------------------------------+
string JsonEscape(string text)
{
   string res = text;
   StringReplace(res, "\\", "\\\\");
   StringReplace(res, "\"", "\\\"");
   StringReplace(res, "\n", "\\n");
   StringReplace(res, "\r", "");
   StringReplace(res, "\t", "  ");
   return res;
}

//+------------------------------------------------------------------+
//| Send Text Message via Telegram API (HTML formatting)             |
//+------------------------------------------------------------------+
bool TelegramSendText(const string message)
{
   if(!InpEnableTelegram || InpBotToken == "YOUR_BOT_TOKEN_HERE" || InpChatID == "YOUR_CHAT_ID_HERE")
      return false;

   string url = "https://api.telegram.org/bot" + InpBotToken + "/sendMessage";
   string headers = "Content-Type: application/json\r\n";

   string json = "{\"chat_id\":\"" + InpChatID + "\","
                 "\"text\":\"" + JsonEscape(message) + "\","
                 "\"parse_mode\":\"HTML\","
                 "\"disable_web_page_preview\":true}";

   char data[];
   StringToCharArray(json, data, 0, WHOLE_ARRAY, CP_UTF8);
   int len = ArraySize(data);
   if(len > 0 && data[len - 1] == 0) ArrayResize(data, len - 1);

   char result[];
   string resHeaders;

   ResetLastError();
   int res = WebRequest("POST", url, headers, 8000, data, result, resHeaders);

   if(res == 200) return true;

   Print("[Telegram Bot] WebRequest Error: ", res, " | GetLastError: ", GetLastError());
   if(res == -1 && GetLastError() == 4014)
   {
      Print("CRITICAL: Add 'https://api.telegram.org' to MT5 -> Tools -> Options -> Expert Advisors -> Allow WebRequest!");
   }
   return false;
}

//+------------------------------------------------------------------+
//| Send Photo via Telegram API (Multipart Form-Data)                 |
//+------------------------------------------------------------------+
bool TelegramSendPhoto(const string photoFileName, const string caption)
{
   if(!InpEnableTelegram || InpBotToken == "YOUR_BOT_TOKEN_HERE" || InpChatID == "YOUR_CHAT_ID_HERE")
      return false;

   // 1. Open the screenshot saved in MQL5\Files
   int hFile = FileOpen(photoFileName, FILE_READ | FILE_BIN);
   if(hFile == INVALID_HANDLE)
   {
      Print("[Telegram Bot] Could not open screenshot file: ", photoFileName, " Err: ", GetLastError());
      // Fallback: send as text message if photo missing
      return TelegramSendText(caption);
   }

   ulong fileSize = FileSize(hFile);
   if(fileSize == 0)
   {
      FileClose(hFile);
      FileDelete(photoFileName);
      return TelegramSendText(caption);
   }

   uchar fileBytes[];
   ArrayResize(fileBytes, (int)fileSize);
   FileReadArray(hFile, fileBytes, 0, (int)fileSize);
   FileClose(hFile);

   // 2. Build multipart/form-data payload
   string boundary = "----GreenArcBoundary" + IntegerToString(GetTickCount());
   string headers  = "Content-Type: multipart/form-data; boundary=" + boundary + "\r\n";

   string partChatID = "--" + boundary + "\r\n" +
                       "Content-Disposition: form-data; name=\"chat_id\"\r\n\r\n" +
                       InpChatID + "\r\n";

   string partParseMode = "--" + boundary + "\r\n" +
                          "Content-Disposition: form-data; name=\"parse_mode\"\r\n\r\n" +
                          "HTML\r\n";

   string partCaption = "";
   if(caption != "")
   {
      partCaption = "--" + boundary + "\r\n" +
                    "Content-Disposition: form-data; name=\"caption\"\r\n\r\n" +
                    caption + "\r\n";
   }

   string partFileHeader = "--" + boundary + "\r\n" +
                           "Content-Disposition: form-data; name=\"photo\"; filename=\"bulletzone_chart.png\"\r\n" +
                           "Content-Type: image/png\r\n\r\n";

   string partClosing = "\r\n--" + boundary + "--\r\n";

   // Convert strings to byte arrays
   uchar bChatID[], bParseMode[], bCaption[], bFileHeader[], bClosing[];
   StringToCharArray(partChatID, bChatID, 0, WHOLE_ARRAY, CP_UTF8);
   if(ArraySize(bChatID) > 0 && bChatID[ArraySize(bChatID)-1] == 0) ArrayResize(bChatID, ArraySize(bChatID)-1);

   StringToCharArray(partParseMode, bParseMode, 0, WHOLE_ARRAY, CP_UTF8);
   if(ArraySize(bParseMode) > 0 && bParseMode[ArraySize(bParseMode)-1] == 0) ArrayResize(bParseMode, ArraySize(bParseMode)-1);

   if(partCaption != "")
   {
      StringToCharArray(partCaption, bCaption, 0, WHOLE_ARRAY, CP_UTF8);
      if(ArraySize(bCaption) > 0 && bCaption[ArraySize(bCaption)-1] == 0) ArrayResize(bCaption, ArraySize(bCaption)-1);
   }

   StringToCharArray(partFileHeader, bFileHeader, 0, WHOLE_ARRAY, CP_UTF8);
   if(ArraySize(bFileHeader) > 0 && bFileHeader[ArraySize(bFileHeader)-1] == 0) ArrayResize(bFileHeader, ArraySize(bFileHeader)-1);

   StringToCharArray(partClosing, bClosing, 0, WHOLE_ARRAY, CP_UTF8);
   if(ArraySize(bClosing) > 0 && bClosing[ArraySize(bClosing)-1] == 0) ArrayResize(bClosing, ArraySize(bClosing)-1);

   // Merge all byte parts
   int totalBytes = ArraySize(bChatID) + ArraySize(bParseMode) + ArraySize(bCaption) +
                    ArraySize(bFileHeader) + ArraySize(fileBytes) + ArraySize(bClosing);

   char data[];
   ArrayResize(data, totalBytes);

   int offset = 0;
   ArrayCopy(data, bChatID, offset, 0, ArraySize(bChatID)); offset += ArraySize(bChatID);
   ArrayCopy(data, bParseMode, offset, 0, ArraySize(bParseMode)); offset += ArraySize(bParseMode);
   if(ArraySize(bCaption) > 0)
   {
      ArrayCopy(data, bCaption, offset, 0, ArraySize(bCaption)); offset += ArraySize(bCaption);
   }
   ArrayCopy(data, bFileHeader, offset, 0, ArraySize(bFileHeader)); offset += ArraySize(bFileHeader);
   ArrayCopy(data, fileBytes, offset, 0, ArraySize(fileBytes)); offset += ArraySize(fileBytes);
   ArrayCopy(data, bClosing, offset, 0, ArraySize(bClosing)); offset += ArraySize(bClosing);

   string url = "https://api.telegram.org/bot" + InpBotToken + "/sendPhoto";
   char result[];
   string resHeaders;

   ResetLastError();
   int res = WebRequest("POST", url, headers, 15000, data, result, resHeaders);

   // Clean up disk file
   FileDelete(photoFileName);

   if(res == 200) return true;

   Print("[Telegram Bot] sendPhoto WebRequest Error: ", res, " | Err: ", GetLastError());
   // Fallback: send text if photo fails
   return TelegramSendText(caption);
}

//+------------------------------------------------------------------+
//| Capture HD Chart Screenshot                                      |
//+------------------------------------------------------------------+
string CaptureScreenshot(const string eventName, ulong ticket)
{
   if(!InpSendScreenshots) return "";

   string fileName = StringFormat("BZ_%s_%llu_%u.png", eventName, ticket, GetTickCount());

   // Force redraw to capture freshest indicators/candles
   ChartRedraw(0);
   Sleep(200);

   if(ChartScreenShot(0, fileName, InpScreenWidth, InpScreenHeight, ALIGN_RIGHT))
   {
      return fileName;
   }

   Print("[Telegram Bot] ChartScreenShot failed. Error: ", GetLastError());
   return "";
}

//+------------------------------------------------------------------+
//| Extract Clean Session Tag or Custom Source from Comment & Magic  |
//+------------------------------------------------------------------+
void GetTradeClassification(long magic, string comment, string &outLabel, string &outTag)
{
   if(magic == InpMagicNumber)
   {
      outLabel = InpStrategyName;
      if(StringFind(comment, "LON") >= 0) outTag = "🏰 London Session";
      else if(StringFind(comment, "NYA") >= 0) outTag = "🗽 NY AM Session";
      else if(StringFind(comment, "NYP") >= 0) outTag = "🌆 NY PM Session";
      else if(StringFind(comment, "ASI") >= 0) outTag = "🌏 Asia Session";
      else outTag = "⚡ BulletZone Setup";
   }
   else if(magic == 0)
   {
      outLabel = "👤 Manual Trade";
      outTag = (comment != "") ? ("📱 " + comment) : "📱 Phone / Terminal";
   }
   else
   {
      outLabel = "🧩 Custom Trade (#" + IntegerToString(magic) + ")";
      outTag = (comment != "") ? ("⚙️ " + comment) : "⚙️ Custom EA";
   }
}

//+------------------------------------------------------------------+
//| Format Minimalist Aesthetic Entry Card                           |
//+------------------------------------------------------------------+
string BuildEntryCard(const TrackedTrade &trade)
{
   string dirEmoji  = (trade.type == POSITION_TYPE_BUY) ? "🟢" : "🔴";
   string dirText   = (trade.type == POSITION_TYPE_BUY) ? "BUY / LONG" : "SELL / SHORT";

   int digits = (int)SymbolInfoInteger(trade.symbol, SYMBOL_DIGITS);
   double pt  = SymbolInfoDouble(trade.symbol, SYMBOL_POINT);

   double riskPts   = (trade.sl > 0) ? MathAbs(trade.openPrice - trade.sl) / pt : 0.0;
   double rewardPts = (trade.tp > 0) ? MathAbs(trade.tp - trade.openPrice) / pt : 0.0;
   double rrRatio   = (riskPts > 0) ? (rewardPts / riskPts) : 0.0;

   string slStr = (trade.sl > 0) ? StringFormat("%s  <i>(%.1f pts)</i>", DoubleToString(trade.sl, digits), riskPts) : "None";
   string tpStr = (trade.tp > 0) ? StringFormat("%s  <i>(%.1f pts)</i>", DoubleToString(trade.tp, digits), rewardPts) : "Open Target";
   string rrStr = (rrRatio > 0) ? StringFormat("1:%.1f", rrRatio) : "Open";

   bool isAlgo = (trade.magic == InpMagicNumber);
   string footer = isAlgo ? "⚡️ <i>GreenArc BulletZone Execution</i>" : "👤 <i>Discretionary / Custom Trade</i>";

   string card = StringFormat(
      "%s <b>%s</b>  |  <b>#%s</b>\n"
      "━━━━━━━━━━━━━━━━━━━━\n"
      "▫️ <b>Type:</b> %s\n"
      "▫️ <b>Source:</b> %s\n"
      "▫️ <b>Entry Price:</b> %s\n"
      "▫️ <b>Stop Loss:</b> %s\n"
      "▫️ <b>Take Profit:</b> %s\n"
      "▫️ <b>Risk/Reward:</b> %s\n"
      "▫️ <b>Volume:</b> %.2f Lots\n"
      "▫️ <b>Ticket:</b> #%llu\n"
      "▫️ <b>Time:</b> %s\n"
      "━━━━━━━━━━━━━━━━━━━━\n"
      "%s",
      dirEmoji, dirText, trade.symbol,
      trade.tradeLabel,
      trade.sourceTag,
      DoubleToString(trade.openPrice, digits),
      slStr,
      tpStr,
      rrStr,
      trade.lots,
      trade.ticket,
      TimeToString(trade.openTime, TIME_DATE | TIME_SECONDS),
      footer
   );

   return card;
}

//+------------------------------------------------------------------+
//| Format Minimalist Aesthetic Exit Card                            |
//+------------------------------------------------------------------+
string BuildExitCard(const TrackedTrade &trade, double closePrice, double netProfit, string reason)
{
   bool isProfit = (netProfit >= 0.0);
   string resultEmoji = isProfit ? "🎯" : "🚨";
   string dirEmoji    = (trade.type == POSITION_TYPE_BUY) ? "🟢" : "🔴";
   string dirText     = (trade.type == POSITION_TYPE_BUY) ? "LONG" : "SHORT";

   int digits = (int)SymbolInfoInteger(trade.symbol, SYMBOL_DIGITS);
   double pt  = SymbolInfoDouble(trade.symbol, SYMBOL_POINT);

   double diff = (trade.type == POSITION_TYPE_BUY) ? (closePrice - trade.openPrice) : (trade.openPrice - closePrice);
   double diffPts = diff / pt;

   string reasonLabel = "Position Closed";
   if(reason == "TP") reasonLabel = "🎯 TAKE PROFIT REACHED";
   else if(reason == "SL") reasonLabel = "🚨 STOP LOSS HIT";
   else if(reason == "BE") reasonLabel = "⚖️ BREAKEVEN EXIT";

   string card = StringFormat(
      "%s <b>%s</b>  |  <b>#%s %s</b>\n"
      "━━━━━━━━━━━━━━━━━━━━\n"
      "▫️ <b>Origin:</b> %s\n"
      "▫️ <b>Outcome:</b> %s\n"
      "▫️ <b>Entry:</b> %s ➔ <b>Exit:</b> %s\n"
      "▫️ <b>Difference:</b> %+.1f pts\n"
      "▫️ <b>Net P/L:</b> <b>%s$%.2f</b>\n"
      "▫️ <b>Volume:</b> %.2f Lots\n"
      "▫️ <b>Ticket:</b> #%llu\n"
      "▫️ <b>Close Time:</b> %s\n"
      "━━━━━━━━━━━━━━━━━━━━\n"
      "%s <i>%s</i>",
      resultEmoji, reasonLabel, trade.symbol, dirText,
      trade.tradeLabel,
      (isProfit ? "Win ✅" : "Loss 🛑"),
      DoubleToString(trade.openPrice, digits),
      DoubleToString(closePrice, digits),
      diffPts,
      (isProfit ? "+" : "-"),
      MathAbs(netProfit),
      trade.lots,
      trade.ticket,
      TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS),
      (isProfit ? "💰" : "🛡️"),
      (isProfit ? "Target secured • Clean execution" : "Risk managed • Moving to next setup")
   );

   return card;
}

//+------------------------------------------------------------------+
//| Format Minimalist Trade Modification Alert (SL / TP Moved)       |
//+------------------------------------------------------------------+
string BuildModifyAlert(const TrackedTrade &trade, double oldSL, double newSL, double oldTP, double newTP, string modType)
{
   string icon = "⚙️";
   string title = "TRADE MODIFIED";

   if(modType == "BE")
   {
      icon  = "⚖️";
      title = "BREAKEVEN SECURED";
   }
   else if(modType == "TRAIL")
   {
      icon  = "📈";
      title = "TRAILING STOP UPDATED";
   }

   int digits = (int)SymbolInfoInteger(trade.symbol, SYMBOL_DIGITS);
   string dir = (trade.type == POSITION_TYPE_BUY) ? "BUY / LONG" : "SELL / SHORT";

   double curPrice = (trade.type == POSITION_TYPE_BUY) ?
                     SymbolInfoDouble(trade.symbol, SYMBOL_BID) :
                     SymbolInfoDouble(trade.symbol, SYMBOL_ASK);

   string card = StringFormat(
      "%s <b>%s</b>  |  <b>#%s</b>\n"
      "━━━━━━━━━━━━━━━━━━━━\n"
      "▫️ <b>Origin:</b> %s\n"
      "▫️ <b>Direction:</b> %s\n"
      "▫️ <b>Ticket:</b> #%llu\n"
      "▫️ <b>Old SL:</b> %s ➔ <b>New SL:</b> <b>%s</b>\n"
      "▫️ <b>Target TP:</b> %s\n"
      "▫️ <b>Current Price:</b> %s\n"
      "▫️ <b>Time:</b> %s\n"
      "━━━━━━━━━━━━━━━━━━━━\n"
      "🔒 <i>%s</i>",
      icon, title, trade.symbol,
      trade.tradeLabel,
      dir,
      trade.ticket,
      DoubleToString(oldSL, digits), DoubleToString(newSL, digits),
      DoubleToString(newTP, digits),
      DoubleToString(curPrice, digits),
      TimeToString(TimeCurrent(), TIME_SECONDS),
      (modType == "BE" ? "Position is now completely risk-free" : "Active protection updated")
   );

   return card;
}

//+------------------------------------------------------------------+
//| Find Tracked Trade Index by Ticket                               |
//+------------------------------------------------------------------+
int FindTrackedIndex(ulong ticket)
{
   for(int i = 0; i < ArraySize(g_TrackedTrades); i++)
   {
      if(g_TrackedTrades[i].ticket == ticket) return i;
   }
   return -1;
}

//+------------------------------------------------------------------+
//| Remove Tracked Trade by Index                                    |
//+------------------------------------------------------------------+
void RemoveTrackedIndex(int index)
{
   int size = ArraySize(g_TrackedTrades);
   if(index < 0 || index >= size) return;

   for(int i = index; i < size - 1; i++)
   {
      g_TrackedTrades[i] = g_TrackedTrades[i + 1];
   }
   ArrayResize(g_TrackedTrades, size - 1);
}

//+------------------------------------------------------------------+
//| Scan and Process Active Positions                                |
//+------------------------------------------------------------------+
void ScanPositions()
{
   int total = PositionsTotal();

   // 1. Check for New Positions and Modifications
   for(int i = total - 1; i >= 0; i--)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket <= 0) continue;

      long magic = PositionGetInteger(POSITION_MAGIC);
      bool isAlgo = (magic == InpMagicNumber);

      if(isAlgo && !InpTrackAlgoTrades) continue;
      if(!isAlgo && !InpTrackCustomTrades) continue;

      string sym = PositionGetString(POSITION_SYMBOL);
      if(InpOnlyCurrentSymbol && sym != _Symbol) continue;

      double curSL = PositionGetDouble(POSITION_SL);
      double curTP = PositionGetDouble(POSITION_TP);

      int idx = FindTrackedIndex(ticket);

      if(idx < 0)
      {
         // NEW TRADE DETECTED!
         int newIdx = ArraySize(g_TrackedTrades);
         ArrayResize(g_TrackedTrades, newIdx + 1);

         string comment = PositionGetString(POSITION_COMMENT);
         string label, tag;
         GetTradeClassification(magic, comment, label, tag);

         g_TrackedTrades[newIdx].ticket         = ticket;
         g_TrackedTrades[newIdx].type           = PositionGetInteger(POSITION_TYPE);
         g_TrackedTrades[newIdx].lots           = PositionGetDouble(POSITION_VOLUME);
         g_TrackedTrades[newIdx].openPrice      = PositionGetDouble(POSITION_PRICE_OPEN);
         g_TrackedTrades[newIdx].sl             = curSL;
         g_TrackedTrades[newIdx].tp             = curTP;
         g_TrackedTrades[newIdx].symbol         = sym;
         g_TrackedTrades[newIdx].comment        = comment;
         g_TrackedTrades[newIdx].magic          = magic;
         g_TrackedTrades[newIdx].openTime       = (datetime)PositionGetInteger(POSITION_TIME);
         g_TrackedTrades[newIdx].entryAlertSent = false;
         g_TrackedTrades[newIdx].tradeLabel     = label;
         g_TrackedTrades[newIdx].sourceTag      = tag;

         if(InpNotifyEntry)
         {
            string entryCard = BuildEntryCard(g_TrackedTrades[newIdx]);
            string shotFile = CaptureScreenshot("ENTRY", ticket);

            if(shotFile != "")
               TelegramSendPhoto(shotFile, entryCard);
            else
               TelegramSendText(entryCard);

            g_TrackedTrades[newIdx].entryAlertSent = true;
         }
      }
      else
      {
         // EXISTING POSITION: Check for SL / TP modifications
         double oldSL = g_TrackedTrades[idx].sl;
         double oldTP = g_TrackedTrades[idx].tp;

         double pt = SymbolInfoDouble(sym, SYMBOL_POINT);

         if(MathAbs(curSL - oldSL) > pt * 0.5 || MathAbs(curTP - oldTP) > pt * 0.5)
         {
            string modType = "MOD";

            // Determine if Breakeven
            double entry = g_TrackedTrades[idx].openPrice;
            if(MathAbs(curSL - entry) <= pt * 20.0 && curSL != 0)
            {
               modType = "BE";
            }
            // Determine if Trailing Stop
            else if((g_TrackedTrades[idx].type == POSITION_TYPE_BUY && curSL > oldSL && curSL > entry) ||
                    (g_TrackedTrades[idx].type == POSITION_TYPE_SELL && curSL < oldSL && curSL < entry && oldSL != 0))
            {
               modType = "TRAIL";
            }

            bool shouldSend = false;
            if(modType == "BE" && InpNotifyBreakeven) shouldSend = true;
            else if(modType == "TRAIL" && InpNotifyTrailing) shouldSend = true;
            else if(modType == "MOD" && InpNotifyModify) shouldSend = true;

            if(shouldSend)
            {
               string modAlert = BuildModifyAlert(g_TrackedTrades[idx], oldSL, curSL, oldTP, curTP, modType);
               TelegramSendText(modAlert);
            }

            g_TrackedTrades[idx].sl = curSL;
            g_TrackedTrades[idx].tp = curTP;
         }
      }
   }

   // 2. Check for Closed Positions (Exit Detection)
   for(int t = ArraySize(g_TrackedTrades) - 1; t >= 0; t--)
   {
      ulong trackedTicket = g_TrackedTrades[t].ticket;

      // If position no longer exists in open positions
      if(!PositionSelectByTicket(trackedTicket))
      {
         // Find the closing deal in account history
         datetime from = g_TrackedTrades[t].openTime;
         datetime to   = TimeCurrent() + 30;

         HistorySelect(from, to);
         int totalDeals = HistoryDealsTotal();

         double exitPrice = 0.0;
         double netProfit = 0.0;
         string exitReason = "CLOSED";

         for(int d = totalDeals - 1; d >= 0; d--)
         {
            ulong dealTicket = HistoryDealGetTicket(d);
            if(dealTicket > 0 && HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID) == trackedTicket)
            {
               long entryType = HistoryDealGetInteger(dealTicket, DEAL_ENTRY);
               if(entryType == DEAL_ENTRY_OUT || entryType == DEAL_ENTRY_INOUT || entryType == DEAL_ENTRY_OUT_BY)
               {
                  exitPrice = HistoryDealGetDouble(dealTicket, DEAL_PRICE);
                  netProfit = HistoryDealGetDouble(dealTicket, DEAL_PROFIT)
                            + HistoryDealGetDouble(dealTicket, DEAL_SWAP)
                            + HistoryDealGetDouble(dealTicket, DEAL_COMMISSION);

                  long reason = HistoryDealGetInteger(dealTicket, DEAL_REASON);
                  if(reason == DEAL_REASON_SL)
                  {
                     double pt = SymbolInfoDouble(g_TrackedTrades[t].symbol, SYMBOL_POINT);
                     if(MathAbs(exitPrice - g_TrackedTrades[t].openPrice) <= pt * 20.0)
                        exitReason = "BE";
                     else
                        exitReason = "SL";
                  }
                  else if(reason == DEAL_REASON_TP)
                  {
                     exitReason = "TP";
                  }
                  break;
               }
            }
         }

         if(exitPrice <= 0.0)
         {
            // Fallback price if deal lookup delayed
            exitPrice = (g_TrackedTrades[t].type == POSITION_TYPE_BUY) ?
                        SymbolInfoDouble(g_TrackedTrades[t].symbol, SYMBOL_BID) :
                        SymbolInfoDouble(g_TrackedTrades[t].symbol, SYMBOL_ASK);
         }

         if(InpNotifyExit)
         {
            string exitCard = BuildExitCard(g_TrackedTrades[t], exitPrice, netProfit, exitReason);
            string shotFile = CaptureScreenshot("EXIT", trackedTicket);

            if(shotFile != "")
               TelegramSendPhoto(shotFile, exitCard);
            else
               TelegramSendText(exitCard);
         }

         RemoveTrackedIndex(t);
      }
   }
}

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   g_Digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   g_Point  = SymbolInfoDouble(_Symbol, SYMBOL_POINT);

   // Populate existing positions on startup so we don't spam old trades
   ArrayResize(g_TrackedTrades, 0);
   int total = PositionsTotal();
   for(int i = 0; i < total; i++)
   {
      ulong ticket = PositionGetTicket(i);
      if(ticket <= 0) continue;

      long magic = PositionGetInteger(POSITION_MAGIC);
      bool isAlgo = (magic == InpMagicNumber);

      if(isAlgo && !InpTrackAlgoTrades) continue;
      if(!isAlgo && !InpTrackCustomTrades) continue;

      string sym = PositionGetString(POSITION_SYMBOL);
      if(InpOnlyCurrentSymbol && sym != _Symbol) continue;

      int idx = ArraySize(g_TrackedTrades);
      ArrayResize(g_TrackedTrades, idx + 1);

      string comment = PositionGetString(POSITION_COMMENT);
      string label, tag;
      GetTradeClassification(magic, comment, label, tag);

      g_TrackedTrades[idx].ticket         = ticket;
      g_TrackedTrades[idx].type           = PositionGetInteger(POSITION_TYPE);
      g_TrackedTrades[idx].lots           = PositionGetDouble(POSITION_VOLUME);
      g_TrackedTrades[idx].openPrice      = PositionGetDouble(POSITION_PRICE_OPEN);
      g_TrackedTrades[idx].sl             = PositionGetDouble(POSITION_SL);
      g_TrackedTrades[idx].tp             = PositionGetDouble(POSITION_TP);
      g_TrackedTrades[idx].symbol         = sym;
      g_TrackedTrades[idx].comment        = comment;
      g_TrackedTrades[idx].magic          = magic;
      g_TrackedTrades[idx].openTime       = (datetime)PositionGetInteger(POSITION_TIME);
      g_TrackedTrades[idx].entryAlertSent = true; // Mark as already alerted
      g_TrackedTrades[idx].tradeLabel     = label;
      g_TrackedTrades[idx].sourceTag      = tag;
   }

   // Heartbeat / Timer every 1 second for instant detection
   EventSetTimer(1);

   Print("[Telegram Bot] GreenArc Telegram Assistant v3.00 Initialized. Tracking ", ArraySize(g_TrackedTrades), " existing trades.");

   if(InpSendStartupMsg && InpEnableTelegram && InpBotToken != "YOUR_BOT_TOKEN_HERE")
   {
      string startupMsg = StringFormat(
         "✨ <b>GREENARC ASSISTANT ONLINE</b>\n"
         "━━━━━━━━━━━━━━━━━━━━\n"
         "▫️ <b>Asset:</b> #%s\n"
         "▫️ <b>Tracking Magic:</b> %d\n"
         "▫️ <b>Screenshots:</b> %s\n"
         "▫️ <b>Status:</b> Ready for Signals 🚀\n"
         "━━━━━━━━━━━━━━━━━━━━\n"
         "⚡️ <i>Connected to MetaTrader 5</i>",
         _Symbol,
         InpMagicNumber,
         (InpSendScreenshots ? "HD Enabled 📸" : "Text Only")
      );
      TelegramSendText(startupMsg);
   }

   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   EventKillTimer();
   Print("[Telegram Bot] Assistant deinitialized. Reason: ", reason);
}

//+------------------------------------------------------------------+
//| Timer event function (Polls every 1 second)                      |
//+------------------------------------------------------------------+
void OnTimer()
{
   ScanPositions();
}

//+------------------------------------------------------------------+
//| Tick event function (Instant on tick arrival)                    |
//+------------------------------------------------------------------+
void OnTick()
{
   ScanPositions();
}
//+------------------------------------------------------------------+
