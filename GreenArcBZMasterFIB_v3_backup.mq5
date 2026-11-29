//+------------------------------------------------------------------+
//|                                      GreenArcBZMasterFIB_v2.mq5  |
//|                        © GreenArcCommune - BulletZone Strategy   |
//|                                     https://www.greenarccommune.com|
//+------------------------------------------------------------------+
#property copyright "© GreenArcCommune"
#property link      "https://www.greenarccommune.com"
#property version   "2.00"
#property strict

#include <Trade\Trade.mqh>
CTrade trade;

//--- ENUM DEFINITIONS -------------------------------------------------

enum ENUM_SESSION_TYPE
{
   SESSION_NONE,
   SESSION_LONDON,
   SESSION_NY_AM,
   SESSION_NY_PM,
   SESSION_ASIA
};

enum ENUM_TRADE_STATE
{
   STATE_WAITING_FOR_SESSION,   // Waiting for next session start
   STATE_SESSION_FORMATION,     // Forming session High/Low
   STATE_TRADING_ACTIVE,        // Formation complete, waiting for signal
   STATE_BUY_PENDING,           // BUY pending order placed
   STATE_SELL_PENDING,          // SELL pending order placed
   STATE_TRADE_EXECUTED,        // Position opened, SL/TP active
   STATE_SESSION_LOCKED         // Session complete, no more trades
};

//--- INPUT PARAMETERS -------------------------------------------------

// ════════════════════════════════════════════════════════════════
// SESSION CONFIGURATION
// ════════════════════════════════════════════════════════════════
input group "╔════ SESSIONS ════╗"
input bool    InpUseLondon      = true;          // Enable London SB
input bool    InpUseNYAM        = true;          // Enable NY AM SB
input bool    InpUseNYPM        = true;          // Enable NY PM SB
input bool    InpUseAsia        = true;          // Enable Asia SB
input bool    InpAutoAdjustDST  = true;          // Auto-adjust IST times for London/NY Daylight Saving

input group "Session Times (Base IST - Winter Standard Time)"
input int     InpAsiaStartH     = 6;             // Asia start hour (IST)
input int     InpAsiaStartM     = 30;            // Asia start minute (IST)
input int     InpAsiaEndH       = 7;             // Asia end hour (IST)
input int     InpAsiaEndM       = 30;            // Asia end minute (IST)

input int     InpLondonStartH   = 15;            // London start hour (IST)
input int     InpLondonStartM   = 30;            // London start minute (IST)
input int     InpLondonEndH     = 16;            // London end hour (IST)
input int     InpLondonEndM     = 30;            // London end minute (IST)

input int     InpNYAMStartH     = 20;            // NY AM start hour (IST)
input int     InpNYAMStartM     = 30;            // NY AM start minute (IST)
input int     InpNYAMEndH       = 21;            // NY AM end hour (IST)
input int     InpNYAMEndM       = 30;            // NY AM end minute (IST)

input int     InpNYPMStartH     = 0;             // NY PM start hour (IST)
input int     InpNYPMStartM     = 30;            // NY PM start minute (IST)
input int     InpNYPMEndH       = 1;             // NY PM end hour (IST)
input int     InpNYPMEndM       = 30;            // NY PM end minute (IST)

// ════════════════════════════════════════════════════════════════
// ENTRY ZONE CONFIGURATION (Fibonacci 1.29 / -0.29)
// ════════════════════════════════════════════════════════════════
input group "╔════ ENTRY ZONES ════╗"
input double  InpUpperZoneMult  = 0.29;          // Upper Zone multiplier (Fibonacci 0.29)
input double  InpLowerZoneMult  = -0.29;         // Lower Zone multiplier (Fibonacci -0.29)
input double  InpSLMultiplier   = 0.25;          // Stop-Loss multiplier (Fibonacci 0.25)
input bool    InpUse3MinTF      = true;          // Use 3-minute timeframe for confirmation
input int     InpConfirmBars    = 1;             // Bars to wait for confirmation candle

input group "╔════ ENTRY RULES ════╗"
input double  InpEntryBufferPts = 0.0;           // Entry buffer in points (0 = none)
input bool    InpOneTradePerSession = true;      // Allow only 1 trade per session
input double  InpMinRangePts    = 0.0;           // Minimum session range to trade (0=any)
input double  InpMaxSpreadFromZone = 15.0;       // Max $ spread from zone to enter (0=disabled)

// ════════════════════════════════════════════════════════════════
// EXIT CONFIGURATION
// ════════════════════════════════════════════════════════════════
input group "╔════ EXIT RULES ════╗"
input bool    InpUseRiskReward  = true;          // Use 1:1 Risk/Reward ratio for TP
input double  InpRiskRewardRatio = 1.0;          // Risk:Reward ratio (1.0 = 1:1)
input bool    InpCloseOnNewSession = false;      // Close trades when new session starts
input bool    InpAllowOverlap   = true;          // Allow positions from multiple sessions
input bool    InpCloseAtDayEnd  = false;         // Close all trades at end of day
input int     InpCloseAtHour    = 20;            // Hour to close (if InpCloseAtDayEnd=true)

// ════════════════════════════════════════════════════════════════
// RISK & MONEY MANAGEMENT
// ════════════════════════════════════════════════════════════════
input group "╔════ RISK MANAGEMENT ════╗"
input bool    InpUseRiskPercent = true;          // Size based on % risk (vs fixed lots)
input double  InpRiskPercent    = 10.0;          // Risk per trade (% of equity)
input double  InpFixedLots      = 0.10;          // Fixed lot size (if not using risk%)
input double  InpMinLots        = 0.01;          // Minimum lot size
input double  InpMaxLots        = 1.0;           // Maximum lot size
input bool    InpMaxOpenTrades  = false;         // Limit open trades
input int     InpMaxTrades      = 1;             // Maximum open trades allowed

// ════════════════════════════════════════════════════════════════
// ORDER MANAGEMENT
// ════════════════════════════════════════════════════════════════
input group "╔════ ORDER SETTINGS ════╗"
input int     InpMagicNumber    = 123456;        // Magic number for order identification
input int     InpSlippage       = 10;            // Slippage tolerance (points)
input int     InpOrderExpMins   = 60;            // Pending order expiration (minutes, 0=session end)

// ════════════════════════════════════════════════════════════════
// DISPLAY & ALERTS
// ════════════════════════════════════════════════════════════════
input group "╔════ DISPLAY & ALERTS ════╗"
input bool    InpDrawLines      = true;          // Draw levels on chart
input bool    InpDrawZones      = true;          // Draw session zones
input bool    InpHighlightFormation = true;      // Highlight formation area with rectangle
input bool    InpKeepPastRanges  = true;         // Keep formation boxes on past ranges
input int     InpMaxPastBoxes    = 10;           // Maximum past boxes to keep on chart
input bool    InpFormationBoxFill = true;        // Fill formation rectangle (semi-transparent zone)
input color   InpFormationBoxColor = clrDodgerBlue; // Formation color (clrDodgerBlue = auto per-session colors)
input int     InpFormationBoxWidth = 2;          // Formation rectangle line width
input ENUM_LINE_STYLE InpFormationBoxStyle = STYLE_SOLID; // Formation rectangle style
input bool    InpShowLabels     = true;          // Show session labels
input bool    InpUseAlerts      = true;          // Enable sound/popup alerts
input bool    InpUsePrintLog    = true;          // Print to journal
input bool    InpSendNotification = false;       // Send push notification to mobile

//--- SESSION STRUCTURE ------------------------------------------------
struct SessionState
{
   bool   active;          // currently inside the session window
   bool   started;         // true on the bar the session started
   bool   ended;           // true on the bar the session ended
   double high;            // session high while active
   double low;             // session low while active
   double finalHigh;       // high at session end
   double finalLow;        // low at session end
   bool   tradeTaken;      // trade executed in this session
   string sessionID;       // unique identifier for this session

   // Constructor to initialize members
   SessionState(): active(false), started(false), ended(false), high(0), low(0), finalHigh(0), finalLow(0), tradeTaken(false), sessionID("") {}
   SessionState(bool a, bool s, bool e, double h, double l, double fh, double fl, bool tt, string sid):
      active(a), started(s), ended(e), high(h), low(l), finalHigh(fh), finalLow(fl), tradeTaken(tt), sessionID(sid) {}
};

//--- GLOBAL STATE VARIABLES -------------------------------------------
SessionState g_London, g_NYAM, g_NYPM, g_Asia;

// Session tracking
ENUM_SESSION_TYPE g_CurrentSession = SESSION_NONE;
string g_SessionID = "";

// Trading state
ENUM_TRADE_STATE g_State = STATE_WAITING_FOR_SESSION;

// Session levels (frozen after formation)
double g_SessionHigh = 0.0;
double g_SessionLow = 0.0;
double g_SessionRange = 0.0;

// Entry zones
double g_UpperZone = 0.0;
double g_LowerZone = 0.0;

// Stop-Loss levels
double g_BUY_SL = 0.0;
double g_SELL_SL = 0.0;

// Take-Profit levels
double g_BUY_TP = 0.0;
double g_SELL_TP = 0.0;

// Entry prices
double g_BUY_Entry = 0.0;
double g_SELL_Entry = 0.0;

// Confirmation tracking
double g_ConfirmCandleHigh = 0.0;
double g_ConfirmCandleLow = 0.0;

// Time tracking
datetime g_LastBarTime = 0;
datetime g_LastBar3M = 0;
datetime g_PendingOrderTime = 0;
datetime g_FormationStartTime = 0;  // When current session formation started
datetime g_FormationEndTime = 0;    // When current session formation ended

// Past formation box tracking
string g_PastBoxNames[];

//+------------------------------------------------------------------+
//| Timezone Conversion from IST to GMT                              |
//| IST (Indian Standard Time) = UTC+5:30 (no DST)                  |
//| London: GMT (UTC+0) or BST (UTC+1) - Last Sun Mar to Last Sun Oct|
//| NY: EST (UTC-5) or EDT (UTC-4) - 2nd Sun Mar to 1st Sun Nov     |
//| Tokyo: JST (UTC+9) - no DST                                      |
//+------------------------------------------------------------------+

// UK DST: Last Sunday of March to Last Sunday of October
bool IsLondonSummerTime()
{
   MqlDateTime tm;
   TimeToStruct(TimeGMT(), tm);

   bool inSummer = false;

   if(tm.mon > 3 && tm.mon < 10)
   {
      inSummer = true;
   }
   else if(tm.mon == 3)
   {
      inSummer = (tm.day - tm.day_of_week >= 25);
   }
   else if(tm.mon == 10)
   {
      inSummer = (tm.day - tm.day_of_week < 25);
   }

   return inSummer;
}

// US DST: Second Sunday of March to First Sunday of November
bool IsNYSummerTime()
{
   MqlDateTime tm;
   TimeToStruct(TimeGMT(), tm);

   bool inSummer = false;

   if(tm.mon > 3 && tm.mon < 11)
   {
      inSummer = true;
   }
   else if(tm.mon == 3)
   {
      inSummer = (tm.day - tm.day_of_week >= 8);
   }
   else if(tm.mon == 11)
   {
      inSummer = (tm.day - tm.day_of_week < 1);
   }

   return inSummer;
}

//--- TIME CONVERSION FUNCTIONS ------------------------------------------
// Note: The old GMTOffset* functions are no longer used.
// All session time conversions now use ConvertISTtoGMT() which handles DST automatically.

// Returns IST offset in seconds: IST = UTC + 5:30 = UTC + 19800 seconds
int GetISTOffsetSeconds()
{
   return 5 * 3600 + 30 * 60;  // 19800 seconds
}

// Get broker's GMT offset (broker server time = GMT + broker offset)
int GetBrokerGMTOffsetSeconds()
{
   datetime nowServer = TimeCurrent();
   datetime nowGMT = TimeGMT();
   int diff = (int)(nowServer - nowGMT);
   // Round to nearest 30 mins (1800s) to eliminate tick latency jitter
   return (int)MathRound((double)diff / 1800.0) * 1800;
}

// Convert broker server time to IST
datetime BarTimeToIST(datetime barServerTime)
{
   int brokerOffset = GetBrokerGMTOffsetSeconds();
   datetime barGMT = barServerTime - brokerOffset;
   return barGMT + GetISTOffsetSeconds(); // IST is UTC+5:30
}

// Get session window times in IST minutes
void GetSessionWindowIST(ENUM_SESSION_TYPE sessionType, int &startMin, int &endMin)
{
   switch(sessionType)
   {
      case SESSION_ASIA:
         startMin = InpAsiaStartH * 60 + InpAsiaStartM;
         endMin   = InpAsiaEndH * 60 + InpAsiaEndM;
         break;

      case SESSION_LONDON:
      {
         int sH = InpLondonStartH;
         int sM = InpLondonStartM;
         int eH = InpLondonEndH;
         int eM = InpLondonEndM;
         if(InpAutoAdjustDST && IsLondonSummerTime())
         {
            sH = (sH - 1 + 24) % 24;
            eH = (eH - 1 + 24) % 24;
         }
         startMin = sH * 60 + sM;
         endMin   = eH * 60 + eM;
         break;
      }

      case SESSION_NY_AM:
      {
         int sH = InpNYAMStartH;
         int sM = InpNYAMStartM;
         int eH = InpNYAMEndH;
         int eM = InpNYAMEndM;
         if(InpAutoAdjustDST && IsNYSummerTime())
         {
            sH = (sH - 1 + 24) % 24;
            eH = (eH - 1 + 24) % 24;
         }
         startMin = sH * 60 + sM;
         endMin   = eH * 60 + eM;
         break;
      }

      case SESSION_NY_PM:
      {
         int sH = InpNYPMStartH;
         int sM = InpNYPMStartM;
         int eH = InpNYPMEndH;
         int eM = InpNYPMEndM;
         if(InpAutoAdjustDST && IsNYSummerTime())
         {
            sH = (sH - 1 + 24) % 24;
            eH = (eH - 1 + 24) % 24;
         }
         startMin = sH * 60 + sM;
         endMin   = eH * 60 + eM;
         break;
      }

      default:
         startMin = 0;
         endMin = 0;
         break;
   }
}

// Check if a bar time falls within a session window
bool IsBarInSessionWindow(datetime barServerTime, ENUM_SESSION_TYPE sessionType)
{
   datetime barIST = BarTimeToIST(barServerTime);
   MqlDateTime dt;
   TimeToStruct(barIST, dt);
   int barMin = dt.hour * 60 + dt.min;

   int startMin, endMin;
   GetSessionWindowIST(sessionType, startMin, endMin);

   if(startMin == endMin) return false;

   if(endMin <= startMin) // crosses midnight
   {
      return (barMin >= startMin || barMin < endMin);
   }
   return (barMin >= startMin && barMin < endMin);
}

//--- CONVERT IST SESSION TIMES TO GMT FOR COMPARISON ---------
// All input session times are given in IST
// This function converts IST times to GMT equivalent for broker comparison
// If DST adjustment is enabled, adjusts IST times by -1 hour for London/NY during DST
void ConvertISTtoGMT(int istStartH, int istStartM, int istEndH, int istEndM,
                     int &gmtStartH, int &gmtStartM, int &gmtEndH, int &gmtEndM,
                     bool adjustLondonDST = false, bool adjustNYDST = false)
{
   // Apply DST adjustments if needed
   int adjustedStartH = istStartH;
   int adjustedStartM = istStartM;
   int adjustedEndH = istEndH;
   int adjustedEndM = istEndM;

   // Check if this is London session and needs DST adjustment
   if(adjustLondonDST && IsLondonSummerTime())
   {
      // Shift London IST times by -1 hour (earlier)
      int totalStartMins = istStartH * 60 + istStartM - 60;  // -1 hour
      int totalEndMins = istEndH * 60 + istEndM - 60;        // -1 hour

      // Handle negative times and wrap around midnight
      if(totalStartMins < 0) totalStartMins += 24 * 60;
      if(totalEndMins < 0) totalEndMins += 24 * 60;

      adjustedStartH = (totalStartMins / 60) % 24;
      adjustedStartM = totalStartMins % 60;
      adjustedEndH = (totalEndMins / 60) % 24;
      adjustedEndM = totalEndMins % 60;
   }
   // Check if this is NY session and needs DST adjustment
   else if(adjustNYDST && IsNYSummerTime())
   {
      // Shift NY IST times by -1 hour (earlier)
      int totalStartMins = istStartH * 60 + istStartM - 60;  // -1 hour
      int totalEndMins = istEndH * 60 + istEndM - 60;        // -1 hour

      // Handle negative times and wrap around midnight
      if(totalStartMins < 0) totalStartMins += 24 * 60;
      if(totalEndMins < 0) totalEndMins += 24 * 60;

      adjustedStartH = (totalStartMins / 60) % 24;
      adjustedStartM = totalStartMins % 60;
      adjustedEndH = (totalEndMins / 60) % 24;
      adjustedEndM = totalEndMins % 60;
   }

   // Convert adjusted IST to GMT (IST is UTC+5:30, subtract 5h 30m to get GMT)
   int totalStartMins = adjustedStartH * 60 + adjustedStartM - (5 * 60 + 30);
   int totalEndMins = adjustedEndH * 60 + adjustedEndM - (5 * 60 + 30);

   // Handle negative times (wrap to previous day)
   if(totalStartMins < 0) totalStartMins += 24 * 60;
   if(totalEndMins < 0) totalEndMins += 24 * 60;

   gmtStartH = (totalStartMins / 60) % 24;
   gmtStartM = totalStartMins % 60;
   gmtEndH = (totalEndMins / 60) % 24;
   gmtEndM = totalEndMins % 60;
}

//--- SESSION WINDOWS --------------------------------------------------
// Check if current time is within a session window
// Input times are in IST, but broker server time may be in GMT or other timezone
// This function converts IST session times to GMT for comparison
bool InSessionWindow(int istStartH, int istStartM, int istEndH, int istEndM, bool isLondon = false, bool isNY = false)
{
   // Convert IST times to GMT, applying DST adjustment if enabled and needed
   int gmtStartH, gmtStartM, gmtEndH, gmtEndM;
   ConvertISTtoGMT(istStartH, istStartM, istEndH, istEndM,
                   gmtStartH, gmtStartM, gmtEndH, gmtEndM,
                   (InpAutoAdjustDST && isLondon), (InpAutoAdjustDST && isNY));

   // Get current broker server time (usually GMT)
   datetime gmt = TimeGMT();
   MqlDateTime tm;
   TimeToStruct(gmt, tm);

   int currentMinutes = tm.hour * 60 + tm.min;
   int startMinutes = gmtStartH * 60 + gmtStartM;
   int endMinutes = gmtEndH * 60 + gmtEndM;

   // Handle sessions that cross midnight
   if(endMinutes <= startMinutes)
   {
      return (currentMinutes >= startMinutes || currentMinutes < endMinutes);
   }

   return (currentMinutes >= startMinutes && currentMinutes < endMinutes);
}

//--- GET CURRENT SESSION NAME (for display) ---------------------------
string GetCurrentSessionName()
{
   if(g_London.active) return "London";
   if(g_NYAM.active) return "NY AM";
   if(g_NYPM.active) return "NY PM";
   if(g_Asia.active) return "Asia";
   return "None";
}

//--- LOGGING FUNCTIONS ------------------------------------------------
void Log(string msg)
{
   if(InpUsePrintLog)
      Print("[BZ v2] ", msg);
}

void LogError(string msg)
{
   Print("[BZ v2 ERROR] ", msg);
}

void SendAlert(string msg)
{
   if(InpUseAlerts)
      Alert("GreenArc BZ: ", msg);
   if(InpSendNotification)
      SendNotification("GreenArc BZ: " + msg);
}

//--- CALCULATE LOT SIZE -----------------------------------------------
double CalcLotSize(double slDistPoints)
{
   if(!InpUseRiskPercent || slDistPoints <= 0)
      return NormalizeDouble(InpFixedLots, 2);

   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);

   double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   double riskAmount = equity * InpRiskPercent / 100.0;
   double lots = riskAmount / (slDistPoints * tickValue);

   if(lots < InpMinLots) lots = InpMinLots;
   if(lots > InpMaxLots) lots = InpMaxLots;
   if(lots < minLot) lots = minLot;
   if(lots > maxLot) lots = maxLot;

   lots = MathFloor(lots / lotStep) * lotStep;
   if(lots <= 0) lots = InpFixedLots;

   return NormalizeDouble(lots, 2);
}

//--- STATE MANAGEMENT -------------------------------------------------
void SetState(ENUM_TRADE_STATE newState)
{
   if(g_State != newState)
   {
      Log("State: " + EnumToString(g_State) + " -> " + EnumToString(newState));
      g_State = newState;
   }
}

//--- UPDATE SESSION STATE ---------------------------------------------
void UpdateSession(SessionState &s, bool enabled, int istStartH, int istStartM, int istEndH, int istEndM, bool isLondon = false, bool isNY = false)
{
   bool inSession = enabled && InSessionWindow(istStartH, istStartM, istEndH, istEndM, isLondon, isNY);

   s.started = (!s.active && inSession);
   s.ended = (s.active && !inSession);

   if(s.started)
   {
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      if(CopyRates(_Symbol, PERIOD_CURRENT, 0, 1, rates) > 0)
      {
         s.high = rates[0].high;
         s.low = rates[0].low;
      }
      s.tradeTaken = false;
   }
   else if(s.active)
   {
      MqlRates rates[];
      ArraySetAsSeries(rates, true);
      if(CopyRates(_Symbol, PERIOD_CURRENT, 0, 1, rates) > 0)
      {
         s.high = MathMax(s.high, rates[0].high);
         s.low = MathMin(s.low, rates[0].low);
      }
   }

   if(s.ended)
   {
      s.finalHigh = s.high;
      s.finalLow = s.low;
   }

   s.active = inSession;
}

//--- SESSION IDENTIFIER -----------------------------------------------
string GetSessionIdentifier(ENUM_SESSION_TYPE sessionType)
{
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);

   string sessionName = "";
   switch(sessionType)
   {
      case SESSION_LONDON: sessionName = "LON"; break;
      case SESSION_NY_AM:  sessionName = "NYA"; break;
      case SESSION_NY_PM:  sessionName = "NYP"; break;
      case SESSION_ASIA:   sessionName = "ASI"; break;
      default:             sessionName = "UNK";
   }

   return StringFormat("%s_%04d%02d%02d_%02d%02d", sessionName, dt.year, dt.mon, dt.day, dt.hour, dt.min);
}

//--- CALCULATE LEVELS -------------------------------------------------
bool CalculateSessionLevels(double hi, double lo)
{
   g_SessionHigh = hi;
   g_SessionLow = lo;
   g_SessionRange = hi - lo;

   double pointValue = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   if(g_SessionRange <= 0 || g_SessionRange < InpMinRangePts * pointValue)
   {
      Log("Session range too small: " + DoubleToString(g_SessionRange / pointValue, 1) + " points");
      return false;
   }

   // Calculate Entry Zones (Fibonacci 1.29 / -0.29)
   g_UpperZone = NormalizeDouble(hi + InpUpperZoneMult * g_SessionRange, _Digits);
   g_LowerZone = NormalizeDouble(lo + InpLowerZoneMult * g_SessionRange, _Digits);

   // Calculate Stop-Loss (Fibonacci 0.25)
   g_BUY_SL = NormalizeDouble(lo + InpSLMultiplier * g_SessionRange, _Digits);
   g_SELL_SL = NormalizeDouble(hi - InpSLMultiplier * g_SessionRange, _Digits);

   // Validate
   if(g_BUY_SL >= hi || g_SELL_SL <= lo)
   {
      LogError("Invalid SL calculation");
      return false;
   }

   Log("=== Session Levels ===");
   Log("High: " + DoubleToString(hi, _Digits) + " | Low: " + DoubleToString(lo, _Digits));
   Log("Range: " + DoubleToString(g_SessionRange / pointValue, 1) + " points");
   Log("Upper Zone: " + DoubleToString(g_UpperZone, _Digits));
   Log("Lower Zone: " + DoubleToString(g_LowerZone, _Digits));
   Log("BUY SL: " + DoubleToString(g_BUY_SL, _Digits));
   Log("SELL SL: " + DoubleToString(g_SELL_SL, _Digits));

   return true;
}

//--- VALIDATE BROKER STOP DISTANCE ------------------------------------
bool ValidateStopDistance(double price, double stopLoss)
{
   double minStop = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * SymbolInfoDouble(_Symbol, SYMBOL_POINT);
   double priceDist = MathAbs(price - stopLoss);

   if(minStop > 0 && priceDist < minStop)
   {
      LogError("Stop distance too close: " + DoubleToString(priceDist / SymbolInfoDouble(_Symbol, SYMBOL_POINT), 1) +
               " < " + DoubleToString(minStop / SymbolInfoDouble(_Symbol, SYMBOL_POINT), 1) + " points");
      return false;
   }

   return true;
}

//--- CHECK FOR ANY POSITION (all sessions) --------------------------------
bool HasAnyPosition()
{
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetTicket(i) > 0 &&
         PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
      {
         return true;
      }
   }
   return false;
}

//--- CHECK FOR CURRENT SESSION POSITION -----------------------------------
bool HasCurrentSessionPosition()
{
   if(g_CurrentSession == SESSION_NONE) return false;

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetTicket(i) > 0 &&
         PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
      {
         string comment = PositionGetString(POSITION_COMMENT);
         // Check if comment matches current session
         if(StringFind(comment, g_SessionID) >= 0)
            return true;
      }
   }
   return false;
}

//--- CHECK FOR PENDING ORDER ------------------------------------------
bool HasPendingOrder()
{
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      if(OrderGetTicket(i) > 0 &&
         OrderGetString(ORDER_SYMBOL) == _Symbol &&
         OrderGetInteger(ORDER_MAGIC) == InpMagicNumber)
      {
         return true;
      }
   }
   return false;
}

//--- CANCEL PENDING ORDER ---------------------------------------------
bool CancelPendingOrder()
{
   for(int i = OrdersTotal() - 1; i >= 0; i--)
   {
      ulong ticket = OrderGetTicket(i);
      if(ticket > 0 &&
         OrderGetString(ORDER_SYMBOL) == _Symbol &&
         OrderGetInteger(ORDER_MAGIC) == InpMagicNumber)
      {
         trade.SetExpertMagicNumber(InpMagicNumber);
         if(trade.OrderDelete(ticket))
         {
            Log("Pending order cancelled: #" + IntegerToString(ticket));
            return true;
         }
         else
         {
            LogError("Failed to cancel order #" + IntegerToString(ticket) + ": " + IntegerToString(GetLastError()));
            return false;
         }
      }
   }
   return true;
}

//--- PLACE BUY ORDER --------------------------------------------------
bool PlaceBuyOrder(double confirmHigh)
{
   double entryPrice = NormalizeDouble(confirmHigh + InpEntryBufferPts * SymbolInfoDouble(_Symbol, SYMBOL_POINT), _Digits);
   double sl = g_BUY_SL;
   double tp = 0;

   if(InpUseRiskReward)
      tp = NormalizeDouble(entryPrice + InpRiskRewardRatio * (entryPrice - sl), _Digits);

   if(!ValidateStopDistance(entryPrice, sl))
      return false;

   double lots = CalcLotSize(MathAbs(entryPrice - sl) / SymbolInfoDouble(_Symbol, SYMBOL_POINT));

   trade.SetExpertMagicNumber(InpMagicNumber);
   trade.SetDeviationInPoints(InpSlippage);

   string comment = "BZ Long [" + g_SessionID + "]";
   if(trade.Buy(lots, _Symbol, 0, sl, tp, comment))
   {
      g_BUY_Entry = entryPrice;
      g_BUY_TP = tp;
      g_PendingOrderTime = TimeCurrent();
      Log("BUY executed: " + DoubleToString(lots, 2) + " lots | Entry: " + DoubleToString(entryPrice, _Digits) +
          " | SL: " + DoubleToString(sl, _Digits) + " | TP: " + DoubleToString(tp, _Digits));
      SendAlert("LONG entry at " + DoubleToString(entryPrice, _Digits));
      return true;
   }

   LogError("BUY order failed: " + IntegerToString(GetLastError()));
   return false;
}

//--- PLACE SELL ORDER -------------------------------------------------
bool PlaceSellOrder(double confirmLow)
{
   double entryPrice = NormalizeDouble(confirmLow - InpEntryBufferPts * SymbolInfoDouble(_Symbol, SYMBOL_POINT), _Digits);
   double sl = g_SELL_SL;
   double tp = 0;

   if(InpUseRiskReward)
      tp = NormalizeDouble(entryPrice - InpRiskRewardRatio * (sl - entryPrice), _Digits);

   if(!ValidateStopDistance(entryPrice, sl))
      return false;

   double lots = CalcLotSize(MathAbs(sl - entryPrice) / SymbolInfoDouble(_Symbol, SYMBOL_POINT));

   trade.SetExpertMagicNumber(InpMagicNumber);
   trade.SetDeviationInPoints(InpSlippage);

   string comment = "BZ Short [" + g_SessionID + "]";
   if(trade.Sell(lots, _Symbol, 0, sl, tp, comment))
   {
      g_SELL_Entry = entryPrice;
      g_SELL_TP = tp;
      g_PendingOrderTime = TimeCurrent();
      Log("SELL executed: " + DoubleToString(lots, 2) + " lots | Entry: " + DoubleToString(entryPrice, _Digits) +
          " | SL: " + DoubleToString(sl, _Digits) + " | TP: " + DoubleToString(tp, _Digits));
      SendAlert("SHORT entry at " + DoubleToString(entryPrice, _Digits));
      return true;
   }

   LogError("SELL order failed: " + IntegerToString(GetLastError()));
   return false;
}

//--- CHART DISPLAY ----------------------------------------------------
void DeleteAllLines()
{
   ObjectDelete(0, "BZ_High");
   ObjectDelete(0, "BZ_Low");
   ObjectDelete(0, "BZ_UpperZone");
   ObjectDelete(0, "BZ_LowerZone");
   ObjectDelete(0, "BZ_BuySL");
   ObjectDelete(0, "BZ_SellSL");
   ObjectDelete(0, "BZ_BuyTP");
   ObjectDelete(0, "BZ_SellTP");
   // Note: BZ_ActiveBox is NOT deleted here - handled by DrawActiveFormationRectangle()
}

void DeleteAllChartObjects()
{
   DeleteAllLines();

   // Delete all past boxes
   for(int i = ArraySize(g_PastBoxNames) - 1; i >= 0; i--)
   {
      ObjectDelete(0, g_PastBoxNames[i]);
   }
   ArrayResize(g_PastBoxNames, 0);

   // Also sweep any remaining BZ_ objects on chart
   int total = ObjectsTotal(0, 0, OBJ_RECTANGLE);
   for(int i = total - 1; i >= 0; i--)
   {
      string name = ObjectName(0, i, 0, OBJ_RECTANGLE);
      if(StringFind(name, "BZ_") == 0)
         ObjectDelete(0, name);
   }
}

void CreateHLine(string name, double price, color clr, int width, ENUM_LINE_STYLE style = STYLE_SOLID)
{
   if(!InpDrawLines) return;
   ObjectCreate(0, name, OBJ_HLINE, 0, 0, price);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
   ObjectSetInteger(0, name, OBJPROP_STYLE, style);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
}

//--- PRUNE PAST BOXES (ENFORCE InpMaxPastBoxes) -------------------------
void PrunePastBoxes()
{
   if(!InpKeepPastRanges || InpMaxPastBoxes <= 0)
   {
      for(int i = ArraySize(g_PastBoxNames) - 1; i >= 0; i--)
         ObjectDelete(0, g_PastBoxNames[i]);
      ArrayResize(g_PastBoxNames, 0);
      return;
   }

   // If number of past boxes exceeds limit, remove oldest ones
   while(ArraySize(g_PastBoxNames) > InpMaxPastBoxes)
   {
      ObjectDelete(0, g_PastBoxNames[0]);
      int size = ArraySize(g_PastBoxNames);
      for(int i = 0; i < size - 1; i++)
         g_PastBoxNames[i] = g_PastBoxNames[i + 1];
      ArrayResize(g_PastBoxNames, size - 1);
   }
}

//--- ARCHIVE HISTORICAL FORMATION BOX -----------------------------------
void ArchiveFormationBox(datetime t1, datetime t2, double hi, double lo, color boxColor)
{
   ArchiveHistoricalBox(t1, t2, hi, lo, boxColor, "", "");
}

void ArchiveHistoricalBox(datetime t1, datetime t2, double hi, double lo, color boxColor, string sessionID, string sessionName = "")
{
   if(!InpHighlightFormation || !InpKeepPastRanges) return;
   if(t1 == 0 || t2 <= t1 || hi <= 0 || lo <= 0) return;

   string boxName = "BZ_PastBox_" + sessionID;

   // Check if already exists
   if(ObjectFind(0, boxName) >= 0)
      return;

   if(ObjectCreate(0, boxName, OBJ_RECTANGLE, 0, t1, hi, t2, lo))
   {
      ObjectSetInteger(0, boxName, OBJPROP_COLOR, boxColor);
      ObjectSetInteger(0, boxName, OBJPROP_STYLE, InpFormationBoxStyle);
      ObjectSetInteger(0, boxName, OBJPROP_WIDTH, InpFormationBoxWidth);
      ObjectSetInteger(0, boxName, OBJPROP_FILL, InpFormationBoxFill);
      ObjectSetInteger(0, boxName, OBJPROP_BACK, true);
      ObjectSetInteger(0, boxName, OBJPROP_SELECTABLE, false);

      int newSize = ArraySize(g_PastBoxNames) + 1;
      ArrayResize(g_PastBoxNames, newSize);
      g_PastBoxNames[newSize - 1] = boxName;

      Log("Historical box archived: " + boxName);
   }

   // Add session label if enabled
   if(InpShowLabels && sessionName != "")
   {
      string lblName = "BZ_PastLbl_" + sessionID;
      if(ObjectFind(0, lblName) < 0)
      {
         ObjectCreate(0, lblName, OBJ_TEXT, 0, t1, hi);
         ObjectSetString(0, lblName, OBJPROP_TEXT, " " + sessionName);
         ObjectSetInteger(0, lblName, OBJPROP_COLOR, boxColor);
         ObjectSetInteger(0, lblName, OBJPROP_FONTSIZE, 9);
         ObjectSetInteger(0, lblName, OBJPROP_ANCHOR, ANCHOR_LOWER);
         ObjectSetInteger(0, lblName, OBJPROP_BACK, false);
      }
   }
}

//--- DRAW HISTORICAL SESSION RANGES ON STARTUP -----------------------
void DrawHistoricalSessions()
{
   if(!InpHighlightFormation || !InpKeepPastRanges || InpMaxPastBoxes <= 0)
      return;

   MqlRates rates[];
   ArraySetAsSeries(rates, true);

   int lookback = MathMin(2000, Bars(_Symbol, PERIOD_CURRENT));
   if(lookback < 100) return;

   if(CopyRates(_Symbol, PERIOD_CURRENT, 0, lookback, rates) < lookback)
      return;

   ENUM_SESSION_TYPE sessionsToCheck[4] = { SESSION_ASIA, SESSION_LONDON, SESSION_NY_AM, SESSION_NY_PM };
   bool sessionsEnabled[4] = { InpUseAsia, InpUseLondon, InpUseNYAM, InpUseNYPM };
   color sessionColors[4] = { clrDarkOrange, clrRoyalBlue, clrLimeGreen, clrMediumOrchid };
   string sessionNames[4] = { "Asia", "London", "NY AM", "NY PM" };

   int boxesDrawn = 0;
   int lastSessionIdx = -1;
   int segStartBar = -1;
   int segEndBar = -1;
   double segHigh = 0;
   double segLow = 999999;
   ENUM_SESSION_TYPE lastSession = SESSION_NONE;

   // Scan backwards through history
   for(int i = 1; i < lookback && boxesDrawn < InpMaxPastBoxes; i++)
   {
      ENUM_SESSION_TYPE barSession = SESSION_NONE;
      int foundIdx = -1;

      // Check which session this bar belongs to
      for(int s = 0; s < 4; s++)
      {
         if(!sessionsEnabled[s]) continue;
         if(IsBarInSessionWindow(rates[i].time, sessionsToCheck[s]))
         {
            barSession = sessionsToCheck[s];
            foundIdx = s;
            break;
         }
      }

      if(barSession != SESSION_NONE)
      {
         if(lastSession == SESSION_NONE || barSession == lastSession)
         {
            // Start or continue session segment
            if(lastSession == SESSION_NONE)
            {
               lastSession = barSession;
               lastSessionIdx = foundIdx;
               segEndBar = i;
               segStartBar = i;
               segHigh = rates[i].high;
               segLow = rates[i].low;
            }
            else
            {
               // Continue same session
               segStartBar = i;
               segHigh = MathMax(segHigh, rates[i].high);
               segLow = MathMin(segLow, rates[i].low);
            }
         }
         else
         {
            // Different session - finalize previous one
            if(lastSession != SESSION_NONE && segStartBar >= 0 && segEndBar >= 0)
            {
               datetime t1 = rates[segStartBar].time;
               datetime t2 = rates[segEndBar].time + PeriodSeconds(PERIOD_CURRENT);
               MqlDateTime dt;
               TimeToStruct(BarTimeToIST(t1), dt);
               string sID = StringFormat("%s_%04d%02d%02d_%02d%02d", sessionNames[lastSessionIdx],
                                         dt.year, dt.mon, dt.day, dt.hour, dt.min);
               color bColor = (InpFormationBoxColor != clrDodgerBlue) ? InpFormationBoxColor : sessionColors[lastSessionIdx];
               ArchiveHistoricalBox(t1, t2, segHigh, segLow, bColor, sID, sessionNames[lastSessionIdx]);
               boxesDrawn++;

               // Set most recent completed session levels if waiting
               if(boxesDrawn == 1 && g_State == STATE_WAITING_FOR_SESSION && g_SessionHigh <= 0)
               {
                  g_CurrentSession = lastSession;
                  if(CalculateSessionLevels(segHigh, segLow))
                  {
                     g_FormationStartTime = t1;
                     g_FormationEndTime = t2;
                     Log("=== Loaded Last Session Levels: " + sessionNames[lastSessionIdx] + " ===");
                  }
               }
            }

            // Start new segment
            lastSession = barSession;
            lastSessionIdx = foundIdx;
            segEndBar = i;
            segStartBar = i;
            segHigh = rates[i].high;
            segLow = rates[i].low;
         }
      }
      else
      {
         // Not in any session - finalize if we were tracking one
         if(lastSession != SESSION_NONE && segStartBar >= 0 && segEndBar >= 0 && boxesDrawn < InpMaxPastBoxes)
         {
            datetime t1 = rates[segStartBar].time;
            datetime t2 = rates[segEndBar].time + PeriodSeconds(PERIOD_CURRENT);
            MqlDateTime dt;
            TimeToStruct(BarTimeToIST(t1), dt);
            string sID = StringFormat("%s_%04d%02d%02d_%02d%02d", sessionNames[lastSessionIdx],
                                      dt.year, dt.mon, dt.day, dt.hour, dt.min);
            color bColor = (InpFormationBoxColor != clrDodgerBlue) ? InpFormationBoxColor : sessionColors[lastSessionIdx];
            ArchiveHistoricalBox(t1, t2, segHigh, segLow, bColor, sID, sessionNames[lastSessionIdx]);
            boxesDrawn++;

            // Set most recent completed session levels if waiting
            if(boxesDrawn == 1 && g_State == STATE_WAITING_FOR_SESSION && g_SessionHigh <= 0)
            {
               g_CurrentSession = lastSession;
               if(CalculateSessionLevels(segHigh, segLow))
               {
                  g_FormationStartTime = t1;
                  g_FormationEndTime = t2;
                  Log("=== Loaded Last Session Levels: " + sessionNames[lastSessionIdx] + " ===");
               }
            }

            lastSession = SESSION_NONE;
            lastSessionIdx = -1;
            segStartBar = -1;
            segEndBar = -1;
         }
      }
   }

   // Finalize last segment if any
   if(lastSession != SESSION_NONE && segStartBar >= 0 && segEndBar >= 0 && boxesDrawn < InpMaxPastBoxes)
   {
      datetime t1 = rates[segStartBar].time;
      datetime t2 = rates[segEndBar].time + PeriodSeconds(PERIOD_CURRENT);
      MqlDateTime dt;
      TimeToStruct(BarTimeToIST(t1), dt);
      string sID = StringFormat("%s_%04d%02d%02d_%02d%02d", sessionNames[lastSessionIdx],
                                dt.year, dt.mon, dt.day, dt.hour, dt.min);
      color bColor = (InpFormationBoxColor != clrDodgerBlue) ? InpFormationBoxColor : sessionColors[lastSessionIdx];
      ArchiveHistoricalBox(t1, t2, segHigh, segLow, bColor, sID, sessionNames[lastSessionIdx]);
   }

   PrunePastBoxes();
   ChartRedraw(0);
   Log("=== Historical sessions drawn: " + IntegerToString(boxesDrawn) + " boxes ===");
}

//--- DRAW ACTIVE FORMATION RECTANGLE -----------------------------------
void DrawActiveFormationRectangle()
{
   if(!InpHighlightFormation || !InpDrawLines) return;

   string name = "BZ_ActiveBox";
   string lblName = "BZ_ActiveLbl";

   double curHigh = 0.0;
   double curLow = 0.0;
   color boxColor = InpFormationBoxColor;
   string sessName = "";
   datetime t1 = g_FormationStartTime;
   datetime t2 = iTime(_Symbol, PERIOD_CURRENT, 0) + PeriodSeconds(PERIOD_CURRENT) * 2;

   // Priority 1: If a session is currently active (forming)
   if(g_London.active)
   {
      curHigh = g_London.high;
      curLow = g_London.low;
      sessName = "London (Forming)";
      if(InpFormationBoxColor == clrDodgerBlue) boxColor = clrRoyalBlue;
   }
   else if(g_NYAM.active)
   {
      curHigh = g_NYAM.high;
      curLow = g_NYAM.low;
      sessName = "NY AM (Forming)";
      if(InpFormationBoxColor == clrDodgerBlue) boxColor = clrLimeGreen;
   }
   else if(g_NYPM.active)
   {
      curHigh = g_NYPM.high;
      curLow = g_NYPM.low;
      sessName = "NY PM (Forming)";
      if(InpFormationBoxColor == clrDodgerBlue) boxColor = clrMediumOrchid;
   }
   else if(g_Asia.active)
   {
      curHigh = g_Asia.high;
      curLow = g_Asia.low;
      sessName = "Asia (Forming)";
      if(InpFormationBoxColor == clrDodgerBlue) boxColor = clrDarkOrange;
   }
   // Priority 2: If a session has completed and we have levels (even if waiting for next session)
   else if(g_SessionHigh > 0 && g_SessionLow > 0 && g_FormationStartTime > 0)
   {
      curHigh = g_SessionHigh;
      curLow = g_SessionLow;
      t2 = (g_FormationEndTime > g_FormationStartTime) ? g_FormationEndTime : (t1 + PeriodSeconds(PERIOD_CURRENT) * 20);

      switch(g_CurrentSession)
      {
         case SESSION_LONDON:
            sessName = "London (Complete)";
            if(InpFormationBoxColor == clrDodgerBlue) boxColor = clrRoyalBlue;
            break;
         case SESSION_NY_AM:
            sessName = "NY AM (Complete)";
            if(InpFormationBoxColor == clrDodgerBlue) boxColor = clrLimeGreen;
            break;
         case SESSION_NY_PM:
            sessName = "NY PM (Complete)";
            if(InpFormationBoxColor == clrDodgerBlue) boxColor = clrMediumOrchid;
            break;
         case SESSION_ASIA:
            sessName = "Asia (Complete)";
            if(InpFormationBoxColor == clrDodgerBlue) boxColor = clrDarkOrange;
            break;
         default:
            sessName = "Formation Range";
            break;
      }
   }
   else
   {
      // No active or completed session - delete the box
      ObjectDelete(0, name);
      ObjectDelete(0, lblName);
      return;
   }

   if(curHigh <= 0 || curLow <= 0 || t1 == 0) return;

   // Create or update the box
   if(ObjectFind(0, name) < 0)
   {
      // Create new box
      ObjectCreate(0, name, OBJ_RECTANGLE, 0, t1, curHigh, t2, curLow);
      ObjectSetInteger(0, name, OBJPROP_COLOR, boxColor);
      ObjectSetInteger(0, name, OBJPROP_STYLE, InpFormationBoxStyle);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, InpFormationBoxWidth);
      ObjectSetInteger(0, name, OBJPROP_FILL, InpFormationBoxFill);
      ObjectSetInteger(0, name, OBJPROP_BACK, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   }
   else
   {
      // Update existing box
      ObjectSetInteger(0, name, OBJPROP_TIME, 0, t1);
      ObjectSetDouble(0, name, OBJPROP_PRICE, 0, curHigh);
      ObjectSetInteger(0, name, OBJPROP_TIME, 1, t2);
      ObjectSetDouble(0, name, OBJPROP_PRICE, 1, curLow);
      ObjectSetInteger(0, name, OBJPROP_COLOR, boxColor);
      ObjectSetInteger(0, name, OBJPROP_STYLE, InpFormationBoxStyle);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, InpFormationBoxWidth);
      ObjectSetInteger(0, name, OBJPROP_FILL, InpFormationBoxFill);
   }

   // Create or update label
   if(InpShowLabels && sessName != "")
   {
      if(ObjectFind(0, lblName) < 0)
      {
         ObjectCreate(0, lblName, OBJ_TEXT, 0, t1, curHigh);
         ObjectSetString(0, lblName, OBJPROP_TEXT, " " + sessName);
         ObjectSetInteger(0, lblName, OBJPROP_COLOR, boxColor);
         ObjectSetInteger(0, lblName, OBJPROP_FONTSIZE, 10);
         ObjectSetInteger(0, lblName, OBJPROP_ANCHOR, ANCHOR_LOWER);
         ObjectSetInteger(0, lblName, OBJPROP_BACK, false);
      }
      else
      {
         ObjectSetInteger(0, lblName, OBJPROP_TIME, 0, t1);
         ObjectSetDouble(0, lblName, OBJPROP_PRICE, 0, curHigh);
         ObjectSetString(0, lblName, OBJPROP_TEXT, " " + sessName);
         ObjectSetInteger(0, lblName, OBJPROP_COLOR, boxColor);
      }
   }
}

void UpdateChartDisplay()
{
   if(!InpDrawLines) return;

   // Only delete horizontal price lines, NOT BZ_ActiveBox
   DeleteAllLines();

   // Draw Fibonacci levels and entry/exit levels for current/completed session
   if(g_SessionHigh > 0) CreateHLine("BZ_High", g_SessionHigh, clrBlue, 2);
   if(g_SessionLow > 0) CreateHLine("BZ_Low", g_SessionLow, clrRed, 2);
   if(g_UpperZone > 0) CreateHLine("BZ_UpperZone", g_UpperZone, clrLime, 2, STYLE_DASH);
   if(g_LowerZone > 0) CreateHLine("BZ_LowerZone", g_LowerZone, clrLime, 2, STYLE_DASH);
   if(g_BUY_SL > 0) CreateHLine("BZ_BuySL", g_BUY_SL, clrOrange, 1);
   if(g_SELL_SL > 0) CreateHLine("BZ_SellSL", g_SELL_SL, clrOrange, 1);
   if(g_BUY_TP > 0) CreateHLine("BZ_BuyTP", g_BUY_TP, clrGreen, 1, STYLE_DOT);
   if(g_SELL_TP > 0) CreateHLine("BZ_SellTP", g_SELL_TP, clrGreen, 1, STYLE_DOT);

   DrawActiveFormationRectangle();
   ChartRedraw(0);  // Force MT5 to redraw immediately
}

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   trade.SetExpertMagicNumber(InpMagicNumber);
   trade.SetDeviationInPoints(InpSlippage);
   trade.SetAsyncMode(false);

   g_LastBarTime = iTime(_Symbol, PERIOD_CURRENT, 0);
   g_LastBar3M = 0;

   Log("GreenArc BZ Master FIB v2.0 initialized");
   Log("Entry Zones: Fib " + DoubleToString(InpUpperZoneMult, 2) + " / " + DoubleToString(InpLowerZoneMult, 2));
   Log("Stop-Loss: Fib " + DoubleToString(InpSLMultiplier, 2));
   Log("Risk/Reward: " + DoubleToString(InpRiskRewardRatio, 1) + ":1");

   // Display timezone and DST information
   MqlDateTime tm;
   TimeToStruct(TimeGMT(), tm);
   Log("=== Timezone & Session Information (IST Base) ===");
   Log("Current GMT Time: " + TimeToString(TimeGMT(), TIME_DATE|TIME_MINUTES|TIME_SECONDS));
   Log("Broker Server Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_MINUTES|TIME_SECONDS));

   // Calculate current IST time (GMT + 5:30)
   datetime istTime = TimeGMT() + (5 * 3600 + 30 * 60);
   Log("Current IST Time: " + TimeToString(istTime, TIME_DATE|TIME_MINUTES|TIME_SECONDS));

   bool londonDST = IsLondonSummerTime();
   bool nyDST = IsNYSummerTime();

   Log("Auto DST Adjustment: " + (InpAutoAdjustDST ? "ENABLED (sessions shift 1hr when exchange DST starts)" : "DISABLED (fixed IST times)"));
   Log("London DST Active: " + (londonDST ? "YES (BST, UTC+1)" : "NO (GMT, UTC+0)"));
   Log("NY DST Active: " + (nyDST ? "YES (EDT, UTC-4)" : "NO (EST, UTC-5)"));
   Log("Tokyo Time: Always UTC+9 (No DST)");

   // Show configured session times in IST and equivalent GMT
   int gmtSH, gmtSM, gmtEH, gmtEM;

   ConvertISTtoGMT(InpAsiaStartH, InpAsiaStartM, InpAsiaEndH, InpAsiaEndM, gmtSH, gmtSM, gmtEH, gmtEM);
   Log(StringFormat("Asia Session:   IST %02d:%02d-%02d:%02d -> GMT %02d:%02d-%02d:%02d",
       InpAsiaStartH, InpAsiaStartM, InpAsiaEndH, InpAsiaEndM, gmtSH, gmtSM, gmtEH, gmtEM));

   ConvertISTtoGMT(InpLondonStartH, InpLondonStartM, InpLondonEndH, InpLondonEndM, gmtSH, gmtSM, gmtEH, gmtEM);
   Log(StringFormat("London Session: IST %02d:%02d-%02d:%02d -> GMT %02d:%02d-%02d:%02d",
       InpLondonStartH, InpLondonStartM, InpLondonEndH, InpLondonEndM, gmtSH, gmtSM, gmtEH, gmtEM));

   ConvertISTtoGMT(InpNYAMStartH, InpNYAMStartM, InpNYAMEndH, InpNYAMEndM, gmtSH, gmtSM, gmtEH, gmtEM);
   Log(StringFormat("NY AM Session:  IST %02d:%02d-%02d:%02d -> GMT %02d:%02d-%02d:%02d",
       InpNYAMStartH, InpNYAMStartM, InpNYAMEndH, InpNYAMEndM, gmtSH, gmtSM, gmtEH, gmtEM));

   ConvertISTtoGMT(InpNYPMStartH, InpNYPMStartM, InpNYPMEndH, InpNYPMEndM, gmtSH, gmtSM, gmtEH, gmtEM);
   Log(StringFormat("NY PM Session:  IST %02d:%02d-%02d:%02d -> GMT %02d:%02d-%02d:%02d",
       InpNYPMStartH, InpNYPMStartM, InpNYPMEndH, InpNYPMEndM, gmtSH, gmtSM, gmtEH, gmtEM));

   Log("================================================");

   // DEBUG: Show time conversion calculations
   int brokerOffset = GetBrokerGMTOffsetSeconds();
   int brokerOffsetHours = brokerOffset / 3600;
   int brokerOffsetMins = (brokerOffset % 3600) / 60;
   Log("Broker GMT Offset: " + IntegerToString(brokerOffsetHours) + "h " + IntegerToString(brokerOffsetMins) + "m");
   Log("Current Broker Time: " + TimeToString(TimeCurrent(), TIME_MINUTES));

   // Calculate IST for current broker time
   datetime curIST = BarTimeToIST(TimeCurrent());
   Log("Current Broker -> IST: " + TimeToString(curIST, TIME_MINUTES));

   // Test session detection
   Log("Checking NY AM session (20:30-21:30 IST):");
   int nyStartMin, nyEndMin;
   GetSessionWindowIST(SESSION_NY_AM, nyStartMin, nyEndMin);
   Log(StringFormat("NY AM IST window: %02d:%02d-%02d:%02d",
                    nyStartMin/60, nyStartMin%60, nyEndMin/60, nyEndMin%60));

   // Draw past formation ranges from history (like an indicator)
   DrawHistoricalSessions();

   // Update levels and active box
   UpdateChartDisplay();

   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   DeleteAllChartObjects();
   Log("EA deinitialized. Reason: " + IntegerToString(reason));
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   // Check for new bar
   datetime currentBarTime = iTime(_Symbol, PERIOD_CURRENT, 0);
   bool isNewBar = (currentBarTime != g_LastBarTime);
   if(isNewBar)
      g_LastBarTime = currentBarTime;

   // Check for new 3-minute bar
   datetime current3MBar = 0;
   bool isNew3MBar = false;
   if(InpUse3MinTF)
   {
      current3MBar = iTime(_Symbol, PERIOD_M3, 0);
      isNew3MBar = (current3MBar != g_LastBar3M);
      if(isNew3MBar)
         g_LastBar3M = current3MBar;
   }

   // Update all sessions (using IST input times, auto-adjust for DST if enabled)
   // Asia: No DST adjustment (Tokyo has no DST)
   UpdateSession(g_Asia, InpUseAsia, InpAsiaStartH, InpAsiaStartM, InpAsiaEndH, InpAsiaEndM, false, false);
   // London: DST adjustment applies
   UpdateSession(g_London, InpUseLondon, InpLondonStartH, InpLondonStartM, InpLondonEndH, InpLondonEndM, true, false);
   // NY sessions: DST adjustment applies
   UpdateSession(g_NYAM, InpUseNYAM, InpNYAMStartH, InpNYAMStartM, InpNYAMEndH, InpNYAMEndM, false, true);
   UpdateSession(g_NYPM, InpUseNYPM, InpNYPMStartH, InpNYPMStartM, InpNYPMEndH, InpNYPMEndM, false, true);

   // Detect session changes
   bool sessionStarted = g_London.started || g_NYAM.started || g_NYPM.started || g_Asia.started;
   bool sessionEnded = g_London.ended || g_NYAM.ended || g_NYPM.ended || g_Asia.ended;

   // Handle session start
   if(sessionStarted)
   {
      if(g_London.started) g_CurrentSession = SESSION_LONDON;
      else if(g_NYAM.started) g_CurrentSession = SESSION_NY_AM;
      else if(g_NYPM.started) g_CurrentSession = SESSION_NY_PM;
      else if(g_Asia.started) g_CurrentSession = SESSION_ASIA;

      g_SessionID = GetSessionIdentifier(g_CurrentSession);
      g_FormationStartTime = iTime(_Symbol, PERIOD_CURRENT, 0);  // Record formation start time

      if(InpCloseOnNewSession && HasAnyPosition())
      {
         trade.PositionClose(_Symbol);
         Log("All positions closed: New session");
      }

      SetState(STATE_SESSION_FORMATION);
      g_SessionHigh = 0;
      g_SessionLow = 0;
      g_UpperZone = 0;
      g_LowerZone = 0;
      g_BUY_Entry = 0;
      g_SELL_Entry = 0;
      g_ConfirmCandleHigh = 0;
      g_ConfirmCandleLow = 0;

      Log("=== Session Started: " + EnumToString(g_CurrentSession) + " [" + g_SessionID + "] ===");
   }

   // Handle session end
   if(sessionEnded)
   {
      double evHi = g_London.ended ? g_London.finalHigh :
                    g_NYAM.ended ? g_NYAM.finalHigh :
                    g_NYPM.ended ? g_NYPM.finalHigh :
                    g_Asia.ended ? g_Asia.finalHigh : 0.0;

      double evLo = g_London.ended ? g_London.finalLow :
                    g_NYAM.ended ? g_NYAM.finalLow :
                    g_NYPM.ended ? g_NYPM.finalLow :
                    g_Asia.ended ? g_Asia.finalLow : 0.0;

      if(CalculateSessionLevels(evHi, evLo))
      {
         // Record formation end time and archive the box
         g_FormationEndTime = iTime(_Symbol, PERIOD_CURRENT, 0);

         // Determine box color based on the session that just ended
         color boxColor = InpFormationBoxColor;
         if(boxColor == clrDodgerBlue)
         {
            if(g_CurrentSession == SESSION_LONDON) boxColor = clrRoyalBlue;
            else if(g_CurrentSession == SESSION_NY_AM) boxColor = clrLimeGreen;
            else if(g_CurrentSession == SESSION_NY_PM) boxColor = clrMediumOrchid;
            else if(g_CurrentSession == SESSION_ASIA) boxColor = clrDarkOrange;
         }

         // Archive the completed formation box
         ArchiveFormationBox(g_FormationStartTime, g_FormationEndTime, evHi, evLo, boxColor);

         SetState(STATE_TRADING_ACTIVE);
         Log("=== Session Ended: " + EnumToString(g_CurrentSession) + " - Ready for Trading ===");
      }
      else
      {
         SetState(STATE_WAITING_FOR_SESSION);
      }
   }

   // End of day close
   if(InpCloseAtDayEnd && HasAnyPosition())
   {
      MqlDateTime tm;
      TimeToStruct(TimeCurrent(), tm);
      if(tm.hour == InpCloseAtHour && tm.min == 0)
      {
         trade.PositionClose(_Symbol);
         Log("All positions closed: End of day");
      }
   }

   // Process by state
   switch(g_State)
   {
      case STATE_TRADING_ACTIVE:
         ProcessTradingActive(isNew3MBar);
         break;

      case STATE_TRADE_EXECUTED:
         ProcessTradeExecuted();
         break;

      case STATE_SESSION_LOCKED:
         // Wait for next session
         break;
   }

   UpdateChartDisplay();
}

//+------------------------------------------------------------------+
//| Process Trading Active State                                     |
//+------------------------------------------------------------------+
void ProcessTradingActive(bool isNew3MBar)
{
   if(g_SessionRange <= 0)
      return;

   // Check if session already has a trade
   if(InpOneTradePerSession)
   {
      bool sessionTradeTaken = false;
      if(g_CurrentSession == SESSION_LONDON) sessionTradeTaken = g_London.tradeTaken;
      else if(g_CurrentSession == SESSION_NY_AM) sessionTradeTaken = g_NYAM.tradeTaken;
      else if(g_CurrentSession == SESSION_NY_PM) sessionTradeTaken = g_NYPM.tradeTaken;
      else if(g_CurrentSession == SESSION_ASIA) sessionTradeTaken = g_Asia.tradeTaken;

      if(sessionTradeTaken)
      {
         SetState(STATE_SESSION_LOCKED);
         return;
      }
   }

   // Check if this session already has a position
   if(HasCurrentSessionPosition())
   {
      SetState(STATE_TRADE_EXECUTED);
      return;
   }

   // If overlap is disabled, check if ANY session has a position
   if(!InpAllowOverlap && HasAnyPosition())
   {
      return; // Wait until other positions close
   }

   // Wait for new 3-minute bar if configured
   if(InpUse3MinTF && !isNew3MBar)
      return;

   // Get previous completed candle
   MqlRates rates[];
   ArraySetAsSeries(rates, true);
   ENUM_TIMEFRAMES tf = InpUse3MinTF ? PERIOD_M3 : PERIOD_CURRENT;

   if(CopyRates(_Symbol, tf, 1, 1, rates) <= 0)
      return;

   double prevClose = rates[0].close;
   double prevHigh = rates[0].high;
   double prevLow = rates[0].low;

   // Calculate tick value for $ spread calculation
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double pointValue = SymbolInfoDouble(_Symbol, SYMBOL_POINT);

   // Check for LONG confirmation
   // Condition: Candle closes ABOVE upper zone AND high breaks above zone
   if(prevClose > g_UpperZone && prevHigh > g_UpperZone && g_ConfirmCandleHigh == 0)
   {
      // Check if candle low is not too far from upper zone (max $15 spread)
      if(InpMaxSpreadFromZone > 0)
      {
         double spreadFromZone = prevLow - g_UpperZone;
         double spreadInDollars = (spreadFromZone / pointValue) * tickValue;

         if(spreadInDollars > InpMaxSpreadFromZone)
         {
            Log("LONG signal SKIPPED: Candle too far from zone ($" + DoubleToString(spreadInDollars, 2) + " > $" + DoubleToString(InpMaxSpreadFromZone, 2) + ")");
            return;
         }
      }

      g_ConfirmCandleHigh = prevHigh;
      Log("LONG confirmation: Close " + DoubleToString(prevClose, _Digits) + " > Upper Zone " + DoubleToString(g_UpperZone, _Digits));
      Log("Confirmation candle High: " + DoubleToString(prevHigh, _Digits) + " - Entry will trigger on HIGH break");

      if(PlaceBuyOrder(prevHigh))
      {
         SetState(STATE_TRADE_EXECUTED);

         if(g_CurrentSession == SESSION_LONDON) g_London.tradeTaken = true;
         else if(g_CurrentSession == SESSION_NY_AM) g_NYAM.tradeTaken = true;
         else if(g_CurrentSession == SESSION_NY_PM) g_NYPM.tradeTaken = true;
         else if(g_CurrentSession == SESSION_ASIA) g_Asia.tradeTaken = true;
      }
   }
   // Check for SHORT confirmation
   // Condition: Candle closes BELOW lower zone AND low breaks below zone
   else if(prevClose < g_LowerZone && prevLow < g_LowerZone && g_ConfirmCandleLow == 0)
   {
      // Check if candle high is not too far from lower zone (max $15 spread)
      if(InpMaxSpreadFromZone > 0)
      {
         double spreadFromZone = g_LowerZone - prevHigh;
         double spreadInDollars = (spreadFromZone / pointValue) * tickValue;

         if(spreadInDollars > InpMaxSpreadFromZone)
         {
            Log("SHORT signal SKIPPED: Candle too far from zone ($" + DoubleToString(spreadInDollars, 2) + " > $" + DoubleToString(InpMaxSpreadFromZone, 2) + ")");
            return;
         }
      }

      g_ConfirmCandleLow = prevLow;
      Log("SHORT confirmation: Close " + DoubleToString(prevClose, _Digits) + " < Lower Zone " + DoubleToString(g_LowerZone, _Digits));
      Log("Confirmation candle Low: " + DoubleToString(prevLow, _Digits) + " - Entry will trigger on LOW break");

      if(PlaceSellOrder(prevLow))
      {
         SetState(STATE_TRADE_EXECUTED);

         if(g_CurrentSession == SESSION_LONDON) g_London.tradeTaken = true;
         else if(g_CurrentSession == SESSION_NY_AM) g_NYAM.tradeTaken = true;
         else if(g_CurrentSession == SESSION_NY_PM) g_NYPM.tradeTaken = true;
         else if(g_CurrentSession == SESSION_ASIA) g_Asia.tradeTaken = true;
      }
   }
}

//+------------------------------------------------------------------+
//| Process Trade Executed State                                     |
//+------------------------------------------------------------------+
void ProcessTradeExecuted()
{
   if(!HasCurrentSessionPosition())
   {
      Log("Position for current session closed");
      if(InpOneTradePerSession)
         SetState(STATE_SESSION_LOCKED);
      else
         SetState(STATE_TRADING_ACTIVE);
   }
}

//+------------------------------------------------------------------+
