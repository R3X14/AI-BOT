"""
Integration Example
How to integrate Telegram notifications into your GreenArc BZ EA
"""

# ════════════════════════════════════════════════════════════════
# STEP 1: In your main EA file (GreenArcBZMasterFIB_v3_backup.mq5)
# ════════════════════════════════════════════════════════════════

# Add this after other includes (around line 11):
#include "GreenArcBZTelegramBridge.mqh"

# ════════════════════════════════════════════════════════════════
# STEP 2: In OnInit() function - Add initialization
# ════════════════════════════════════════════════════════════════

"""
int OnInit()
{
   // ... existing initialization code ...

   // Initialize Telegram Bridge (add this)
   if(!InitTelegramBridge())
   {
      Print("⚠️  Telegram Bridge failed to initialize");
      // Don't return INIT_FAILED - still allow EA to run
   }

   // ... rest of OnInit() ...
   return(INIT_SUCCEEDED);
}
"""

# ════════════════════════════════════════════════════════════════
# STEP 3: In OnDeinit() function - Add cleanup
# ════════════════════════════════════════════════════════════════

"""
void OnDeinit(const int reason)
{
   // Send shutdown notification
   SendShutdownNotification();

   // ... existing cleanup code ...
}
"""

# ════════════════════════════════════════════════════════════════
# STEP 4: In PlaceBuyOrder() - Add after successful trade execution
# ════════════════════════════════════════════════════════════════

"""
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

      // ✅ ADD THIS - Send Telegram notification
      ulong orderTicket = trade.ResultOrder();
      if(orderTicket > 0)
      {
         TelegramNotifyEntry(
            orderTicket,
            1,                    // direction: 1 = LONG, -1 = SHORT
            entryPrice,
            sl,
            tp,
            lots,
            g_SessionID
         );
      }

      return true;
   }

   LogError("BUY order failed: " + IntegerToString(GetLastError()));
   return false;
}
"""

# ════════════════════════════════════════════════════════════════
# STEP 5: In PlaceSellOrder() - Add after successful trade execution
# ════════════════════════════════════════════════════════════════

"""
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

      // ✅ ADD THIS - Send Telegram notification
      ulong orderTicket = trade.ResultOrder();
      if(orderTicket > 0)
      {
         TelegramNotifyEntry(
            orderTicket,
            -1,                   // direction: 1 = LONG, -1 = SHORT
            entryPrice,
            sl,
            tp,
            lots,
            g_SessionID
         );
      }

      return true;
   }

   LogError("SELL order failed: " + IntegerToString(GetLastError()));
   return false;
}
"""

# ════════════════════════════════════════════════════════════════
# STEP 6: Handle position closures - Add this function
# ════════════════════════════════════════════════════════════════

"""
void CheckAndNotifyClosedPositions()
{
   // This function should be called in OnTick()
   // It checks if any positions from your session have closed

   static int lastPositionCount = 0;
   int currentPositionCount = 0;

   // Count current positions with your magic number
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(PositionGetTicket(i) > 0 &&
         PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == InpMagicNumber)
      {
         currentPositionCount++;
      }
   }

   // If position count decreased, check closed deals
   if(currentPositionCount < lastPositionCount)
   {
      // Check history for closed deals
      for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
      {
         ulong ticket = HistoryDealGetTicket(i);

         if(ticket > 0 &&
            HistoryDealGetString(ticket, DEAL_SYMBOL) == _Symbol &&
            HistoryDealGetInteger(ticket, DEAL_MAGIC) == InpMagicNumber)
         {
            int dealType = (int)HistoryDealGetInteger(ticket, DEAL_TYPE);

            // If it's a closing deal (OUT position)
            if(dealType == DEAL_TYPE_SELL || dealType == DEAL_TYPE_BUY)
            {
               double openPrice = HistoryDealGetDouble(ticket, DEAL_PRICE);
               double closePrice = HistoryDealGetDouble(ticket, DEAL_VOLUME);
               double pl = HistoryDealGetDouble(ticket, DEAL_PROFIT);
               double lots = HistoryDealGetDouble(ticket, DEAL_VOLUME);

               // Send exit notification
               // TelegramNotifyExit(ticket, direction, openPrice, closePrice, pl, lots, sessionName, exitReason);
            }
         }
      }
   }

   lastPositionCount = currentPositionCount;
}
"""

# ════════════════════════════════════════════════════════════════
# STEP 7: Session notifications - Add in session handling
# ════════════════════════════════════════════════════════════════

"""
// When session starts:
if(sessionStarted)
{
   // ... existing code ...

   // ✅ ADD THIS - Send session start notification
   TelegramNotifySession(GetSessionName(g_CurrentSession), "START");
}

// When session ends:
if(sessionEnded)
{
   // ... existing code ...

   // ✅ ADD THIS - Send session end notification
   TelegramNotifySession(GetSessionName(g_CurrentSession), "END", evHi, evLo);
}
"""

# ════════════════════════════════════════════════════════════════
# QUICK START CHECKLIST
# ════════════════════════════════════════════════════════════════

CHECKLIST = """
✅ Integration Checklist:

1. [ ] Copy GreenArcBZTelegramBridge.mqh to same folder as EA
2. [ ] Add #include "GreenArcBZTelegramBridge.mqh" at top of EA
3. [ ] Call InitTelegramBridge() in OnInit()
4. [ ] Call SendShutdownNotification() in OnDeinit()
5. [ ] Add TelegramNotifyEntry() after PlaceBuyOrder() success
6. [ ] Add TelegramNotifyEntry() after PlaceSellOrder() success
7. [ ] Handle position closures with TelegramNotifyExit()
8. [ ] (Optional) Add session notifications
9. [ ] Compile EA and verify no errors
10. [ ] Set InpEnableTelegramBridge = true in EA inputs
11. [ ] Run python telegram_watcher.py in background
12. [ ] Test: Place a trade and check Telegram for notification

That's it! Your EA is now connected to Telegram! 🎉
"""

print(CHECKLIST)
