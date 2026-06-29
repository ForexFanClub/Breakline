//+------------------------------------------------------------------+
//|                                                     BreakLine.mq5 |
//|                                            Signup Expert co. ltd. |
//|                                        https://www.signup.expert/ |
//+------------------------------------------------------------------+
#property copyright "Signup Expert co. ltd."
#property link      "https://www.signupexpert.co.th/"
#property version   "1.01"
#property indicator_chart_window
#property indicator_plots 0

enum on_off
  {
   ON = 1,                          // ON
   OFF = 0                          // OFF
  };
enum h_t
  {
   h_line = 1,                      // Horizontal Line
   t_line = 0                       // Trend Line
  };
enum A_select
  {
   i0on = 1,                        // Touch
   i0off = 0                        // Close Break
  };

enum line
  {
   dash = 1,                        // Dash
   dot = 2,                         // Dot
   dashdot = 3,                     // Dash Dot
   dashdotdot = 4                   // Dash Dot Dot
  };

input string line_conf = "≪ Line Settings ≫";
input h_t l_style = 0;                      // Line Display Style
input color linecolorres = C'0,90,180';   // Resistance Line Color
input int linewidthres00 = 1;              // Resistance Line Width
input color linecolorsup = C'180,0,90';    // Support Line Color
input int linewidthsup = 1;                // Support Line Width
input int linewidthsup00 = 1;              // Support Line Width

input string alert_conf = "≪ Alert Settings ≫";
input A_select a_select = 1;               // Alert Timing
input line line_style = 2;                 // Line Style After Alert
input string alert_tool = "≪ Alert Notification Settings ≫";
input on_off e_mail = 0;                   // Email Notification
input on_off push_alert = 0;               // Push Notification

// 高DPI対応フォントサイズ設定
input string UI_conf = "≪ UI Font Settings ≫";
input int UI_FontSize = 11;                    // UI Font Size (100%=8-9, 150%=6-7)
input string UI_help = "※Windows 150% scaling: Use 6-7 for UI";

// Fixed panel position variables (Bottom Right) - 元の座標に戻す
int panel_x = 167, panel_y = 622;
int X_Distance = 1, Y_Distance = 1;

color line_color_res, line_color_sup;
int line_width_res00, line_width_sup00;
int line_width_res01 = 1, line_width_sup01 = 1;

string line_res = "Resistance(Trend)";
string line_sup = "Support(Trend)";
ENUM_OBJECT obj_style = OBJ_TREND;

// Alert counters
int res_alert_count = 0, sup_alert_count = 0;

// Button control variables
int AL_cl = 0, RS_cl = 0, RL_cl = 0, SL_cl = 0;

// Constants for UI elements
int visible_time = OBJ_PERIOD_M1 | OBJ_PERIOD_M5 | OBJ_PERIOD_M15 | OBJ_PERIOD_M30 | OBJ_PERIOD_H1 | OBJ_PERIOD_H4 | OBJ_PERIOD_D1;

string button_name[8] = {"LJP_ALbTn", "Yellow_ALbTn", "Blue_ALbTn", "Red_ALbTn", "Alt_ALbTn", "Rss_ALbTn","Spt_ALbTn","Rst_ALbTn"};
string button_text[8] = {"BreakLine","OFF","ON","ON","Alert","Resistance","Support","Reset"};
int button_Xsize[8] = {160, 50, 50, 50, 109, 109, 109, 160};
int button_Ysize[8] = {32, 28, 28, 28, 28, 28, 28, 28};
int botton_Xdist[8] = {0, 1, 1, 1, 52, 52, 52, 1};
int botton_Ydist[8] = {-9, -42, -72, -102, -42, -72, -102, -133};

string obj_state;
bool initialization_complete = false;

//+------------------------------------------------------------------+
//| Custom indicator initialization function                         |
//+------------------------------------------------------------------+
int OnInit()
  {
   // タイマーを停止
   EventKillTimer();
   
   // 初期化フラグをリセット
   initialization_complete = false;
   
   // Initialize line colors and widths - パラメーターの値をそのまま使用
   line_color_res = linecolorres;
   line_color_sup = linecolorsup;
   line_width_res00 = linewidthres00;
   line_width_sup00 = linewidthsup;    // パラメーター名を変更
   
   Print("OnInit - Using parameter values directly:");
   
   // Load saved state FIRST
   LoadObjectState();
   
   // 強制的に全てのオブジェクトをクリーンアップ（軽量化）
   CleanupAllObjects();
   
   // パネル位置を検証・調整
   ValidatePanelPosition();
   
   // Create UI elements
   CreateUserInterface();
   
   // Create support and resistance lines
   CreateSupportResistanceLines();
   
   // Restore saved state AFTER UI creation
   RestoreObjectState();
   
   // 初期化完了フラグを設定
   initialization_complete = true;
   
   // タイマーを開始
   EventSetTimer(3);
   
   return(INIT_SUCCEEDED);
  }

//+------------------------------------------------------------------+
//| Custom indicator deinitialization function                       |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   // 初期化が完了していない場合は何もしない
   if(!initialization_complete) return;
   
   // タイマーを停止
   EventKillTimer();
   
   // 修正: より多くの理由で状態を保存
   if(reason == REASON_PARAMETERS || 
      reason == REASON_RECOMPILE || 
      reason == REASON_CHARTCHANGE ||
      reason == REASON_CHARTCLOSE ||
      reason == REASON_TEMPLATE)
     {
      SaveObjectState();
     }
   
   // プログラム削除時のみ完全クリーンアップ
   if(reason == REASON_REMOVE || reason == REASON_PROGRAM)
     {
      CleanupAllObjects();
      FileDelete("AL_obj_state.txt");
     }
  }

//+------------------------------------------------------------------+
//| Chart event handler                                              |
//+------------------------------------------------------------------+
void OnChartEvent(const int id, const long& lparam, const double& dparam, const string& sparam)
  {
   // 初期化が完了していない場合は処理しない
   if(!initialization_complete) return;
   
   // パネル位置を更新（存在チェック付き）
   if(ObjectFind(0, "panel_ALbTn") >= 0)
     {
      panel_y = (int)(ObjectGetInteger(0,"panel_ALbTn",OBJPROP_YDISTANCE)) - 9;
      panel_x = (int)(ObjectGetInteger(0,"panel_ALbTn",OBJPROP_XDISTANCE));
     }
   
   // Handle line property changes
   HandleLineChanges(id, sparam);
   
   // Handle button clicks
   HandleButtonClicks(id, sparam);
   
   // Handle object selection
   HandleObjectSelection(id);
   
   // Handle delete key press
   HandleDeleteKey(id, lparam);
   
   // Handle panel interactions
   HandlePanelInteractions(id, sparam);
  }

//+------------------------------------------------------------------+
//| Timer function                                                   |
//+------------------------------------------------------------------+
void OnTimer()
  {
   // リセットボタンの状態をリセット
   if(ObjectFind(0, "Rst_ALbTn") >= 0)
     {
      ObjectSetInteger(0, "Rst_ALbTn", OBJPROP_STATE, false);
     }
   
   // UIの整合性チェック
   CheckUIIntegrity();
   
   return;
  }

//+------------------------------------------------------------------+
//| OnCalculate function for calculations                           |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   // 初期化が完了していない場合は処理しない
   if(!initialization_complete) return(0);
   
   // Only process new bars to improve performance
   if(rates_total <= 1) return(0);
   
   // Calculate limit similar to MT4 IndicatorCounted logic
   int limit;
   if(prev_calculated == 0)
     {
      limit = rates_total - 1;  // First run
     }
   else
     {
      limit = rates_total - prev_calculated;  // New bars since last calculation
     }
   
   // Limit should be 0 for current bar updates, 1 for new bar
   if(limit > 1) limit = 1;
   
   // Process alerts for trend lines
   if(l_style != 1)
     {
      ProcessTrendLineAlerts(rates_total, time, close, limit);
     }
   else
     {
      ProcessHorizontalLineAlerts(rates_total, time, close, limit);
     }
   
   return(rates_total);
  }

//+------------------------------------------------------------------+
//| パネル位置の検証と調整                                            |
//+------------------------------------------------------------------+
void ValidatePanelPosition()
  {
   // 元の座標を保持 - 初期値が設定されている場合はそのまま使用
   if(panel_x == 167 && panel_y == 622)
     {
      return; // 元の座標のまま使用
     }
   
   // チャートサイズを取得
   int chart_width = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
   int chart_height = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
   
   // パネルがチャート外に出ないように調整
   if(panel_x < 10) panel_x = 10;
   if(panel_y < 10) panel_y = 10;
   
   // 右下角からの距離で計算（CORNER_RIGHT_LOWER使用時）
   if(panel_x > chart_width - 200) panel_x = chart_width - 200;
   if(panel_y > chart_height - 200) panel_y = chart_height - 200;
   
   // 最小値チェック
   if(panel_x < 200) panel_x = 200;
   if(panel_y < 200) panel_y = 200;
  }

//+------------------------------------------------------------------+
//| UIの整合性チェック                                               |
//+------------------------------------------------------------------+
void CheckUIIntegrity()
  {
   // 主要なUI要素が存在するかチェック
   if(ObjectFind(0, "panel_ALbTn") < 0 || 
      ObjectFind(0, "ALController") < 0 ||
      ObjectFind(0, "Blue_ALbTn") < 0 ||
      ObjectFind(0, "Red_ALbTn") < 0)
     {
      // UI要素が欠けている場合は再作成
      Print("UI integrity check failed - recreating UI");
      CreateUserInterface();
      RestoreObjectState();
     }
  }

//+------------------------------------------------------------------+
//| 強制的に全てのオブジェクトをクリーンアップ（使用停止）              |
//+------------------------------------------------------------------+
void ForceCleanupAllObjects()
  {
   // 軽量化のため、通常のクリーンアップを使用
   CleanupAllObjects();
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Load object state from file                                     |
//+------------------------------------------------------------------+
void LoadObjectState()
  {
   int handle = FileOpen("AL_obj_state.txt", FILE_READ|FILE_TXT);
   if(handle != INVALID_HANDLE)
     {
      obj_state = FileReadString(handle);
      FileClose(handle);
     }
   else
     {
      obj_state = ""; // ファイルが存在しない場合は空文字列
     }
  }

//+------------------------------------------------------------------+
//| Save object state to file                                       |
//+------------------------------------------------------------------+
void SaveObjectState()
  {
   // オブジェクトの存在チェック付きで状態を保存
   string state = "";
   
   if(ObjectFind(0, "Yellow_ALbTn") >= 0)
      state += IntegerToString(ObjectGetInteger(0, "Yellow_ALbTn", OBJPROP_STATE));
   else
      state += "0";
   
   if(ObjectFind(0, "Blue_ALbTn") >= 0)
      state += "," + IntegerToString(ObjectGetInteger(0, "Blue_ALbTn", OBJPROP_STATE));
   else
      state += ",1";
   
   if(ObjectFind(0, "Red_ALbTn") >= 0)
      state += "," + IntegerToString(ObjectGetInteger(0, "Red_ALbTn", OBJPROP_STATE));
   else
      state += ",1";
   
   // ライン情報を保存
   if(ObjectFind(0, line_res) >= 0)
     {
      state += "," + IntegerToString(ObjectGetInteger(0, line_res, OBJPROP_STYLE));
      state += "," + IntegerToString(ObjectGetInteger(0, line_res, OBJPROP_WIDTH));
      state += "," + IntegerToString(ObjectGetInteger(0, line_res, OBJPROP_COLOR));
     }
   else
     {
      state += ",0,0,0";
     }
   
   if(ObjectFind(0, line_sup) >= 0)
     {
      state += "," + IntegerToString(ObjectGetInteger(0, line_sup, OBJPROP_STYLE));
      state += "," + IntegerToString(ObjectGetInteger(0, line_sup, OBJPROP_WIDTH));
      state += "," + IntegerToString(ObjectGetInteger(0, line_sup, OBJPROP_COLOR));
     }
   else
     {
      state += ",0,0,0";
     }
   
   // パネル位置を保存
   if(ObjectFind(0, "panel_ALbTn") >= 0)
     {
      state += "," + IntegerToString(ObjectGetInteger(0, "panel_ALbTn", OBJPROP_XDISTANCE));
      state += "," + IntegerToString(ObjectGetInteger(0, "panel_ALbTn", OBJPROP_YDISTANCE) - 9);
     }
   else
     {
      state += "," + IntegerToString(panel_x) + "," + IntegerToString(panel_y);
     }
   
   // カラー情報を保存
   state += "," + IntegerToString((int)linecolorres);
   state += "," + IntegerToString((int)linecolorsup);
   
   // ファイルに保存
   int handle = FileOpen("AL_obj_state.txt", FILE_WRITE|FILE_TXT);
   if(handle != INVALID_HANDLE)
     {
      FileWriteString(handle, state);
      FileClose(handle);
     }
   else
     {
      Print("Error: Cannot save object state file");
     }
  }

//+------------------------------------------------------------------+
//| Clean up existing objects                                       |
//+------------------------------------------------------------------+
void CleanupObjects()
  {
   int total = ObjectsTotal(0);
   for(int i = total - 1; i >= 0; i--)
     {
      string ObjName = ObjectName(0, i);
      if(StringFind(ObjName, "ALbTn") >= 0 || StringFind(ObjName, "ALController") >= 0)
         ObjectDelete(0, ObjName);
     }
  }

//+------------------------------------------------------------------+
//| Clean up all objects                                           |
//+------------------------------------------------------------------+
void CleanupAllObjects()
  {
   int total = ObjectsTotal(0);
   for(int i = total - 1; i >= 0; i--)
     {
      string ObjName = ObjectName(0, i);
      if(StringFind(ObjName, "ALbTn") >= 0 || StringFind(ObjName, "ALController") >= 0)
         ObjectDelete(0, ObjName);
     }
   ObjectDelete(0, "Support(Trend)");
   ObjectDelete(0, "Support(Horizontal)");
   ObjectDelete(0, "Resistance(Trend)");
   ObjectDelete(0, "Resistance(Horizontal)");
  }

//+------------------------------------------------------------------+
//| Create user interface                                           |
//+------------------------------------------------------------------+
void CreateUserInterface()
  {
   // Create movable panel
   if(ObjectFind(0, "panel_ALbTn") < 0)
     {
      create_button("panel_ALbTn", "BreakLine", panel_x, panel_y + 9, 160, 32);
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_STATE, 0);
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_SELECTABLE, true);
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_SELECTED, true); // 元に戻す: 移動のため選択状態にする
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_BGCOLOR, C'29,17,12');
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_COLOR, clrWhite);
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_BORDER_COLOR, clrWhite);
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_ZORDER, 1);
     }
   
   // Update panel position
   if(ObjectFind(0, "panel_ALbTn") >= 0)
     {
      panel_y = (int)(ObjectGetInteger(0, "panel_ALbTn", OBJPROP_YDISTANCE)) - 9;
      panel_x = (int)(ObjectGetInteger(0, "panel_ALbTn", OBJPROP_XDISTANCE));
     }
   
   // Create main controller background
   if(ObjectFind(0, "ALController") < 0)
     {
      ObjectCreate(0, "ALController", OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, "ALController", OBJPROP_CORNER, 3); // Bottom Right
      ObjectSetInteger(0, "ALController", OBJPROP_BGCOLOR, White);
      ObjectSetInteger(0, "ALController", OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, "ALController", OBJPROP_SELECTED, false);
      ObjectSetInteger(0, "ALController", OBJPROP_XSIZE, 168);
      ObjectSetInteger(0, "ALController", OBJPROP_YSIZE, 163);
      ObjectSetInteger(0, "ALController", OBJPROP_XDISTANCE, panel_x + (X_Distance * 4));
      ObjectSetInteger(0, "ALController", OBJPROP_YDISTANCE, panel_y + (Y_Distance * 4));
      ObjectSetInteger(0, "ALController", OBJPROP_BACK, false);
      ObjectSetInteger(0, "ALController", OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, "ALController", OBJPROP_TIMEFRAMES, visible_time);
     }
   
   // Create buttons
   for(int i = 0; i < ArraySize(button_name); i++)
     {
      if(ObjectFind(0, button_name[i]) < 0) // 存在しない場合のみ作成
        {
         int x_pos = panel_x - (X_Distance * botton_Xdist[i]);
         int y_pos = panel_y - (Y_Distance * botton_Ydist[i]);
         
         create_button(button_name[i], button_text[i], x_pos, y_pos, button_Xsize[i], button_Ysize[i]);
         ObjectSetString(0, button_name[i], OBJPROP_FONT, "Segoe UI");
         ObjectSetInteger(0, button_name[i], OBJPROP_FONTSIZE, UI_FontSize);
         
         if(i == 0)
           {
            ObjectSetInteger(0, button_name[i], OBJPROP_STATE, 0);
            ObjectSetInteger(0, button_name[i], OBJPROP_BGCOLOR, C'29,17,12');
            ObjectSetInteger(0, button_name[i], OBJPROP_COLOR, White);
            ObjectSetInteger(0, button_name[i], OBJPROP_BORDER_COLOR, clrWhite);
            ObjectSetInteger(0, button_name[i], OBJPROP_STATE, false);
           }
         else if(i >= 1 && i < 4)
           {
            if(i == 1)
              {
               continue;
              }
            else if(i == 2)
              {
               ObjectSetInteger(0, button_name[i], OBJPROP_BGCOLOR, line_color_res);
               ObjectSetInteger(0, button_name[i], OBJPROP_STATE, true);
               ObjectSetInteger(0, button_name[i], OBJPROP_COLOR, clrWhite);
              }
            else if(i == 3)
              {
               ObjectSetInteger(0, button_name[i], OBJPROP_BGCOLOR, line_color_sup);
               ObjectSetInteger(0, button_name[i], OBJPROP_STATE, true);
               ObjectSetInteger(0, button_name[i], OBJPROP_COLOR, clrWhite);
              }
           }
         else
           {
            if(i >= 4 && i <= 6)
              {
               ObjectSetInteger(0, button_name[i], OBJPROP_BGCOLOR, C'240,240,240');
               ObjectSetInteger(0, button_name[i], OBJPROP_COLOR, C'80,80,80');
               ObjectSetInteger(0, button_name[i], OBJPROP_BORDER_COLOR, C'200,200,200');
              }
            else if(i == 7)
              {
               ObjectSetInteger(0, button_name[i], OBJPROP_BGCOLOR, C'248,248,248');
               ObjectSetInteger(0, button_name[i], OBJPROP_COLOR, C'80,80,80');
               ObjectSetInteger(0, button_name[i], OBJPROP_BORDER_COLOR, C'169,169,169');
              }
           }
        }
     }
  }

//+------------------------------------------------------------------+
//| Create support and resistance lines                            |
//+------------------------------------------------------------------+
void CreateSupportResistanceLines()
  {
   int bars_visible = (int)ChartGetInteger(0, CHART_VISIBLE_BARS);
   int calc_bars = MathMin(bars_visible / 3, 100); // Limit calculation for performance
   
   // Determine line type and clean up opposite type
   if(l_style == true)
     {
      line_res = "Resistance(Horizontal)";
      line_sup = "Support(Horizontal)";
      obj_style = OBJ_HLINE;
      ObjectDelete(0, "Resistance(Trend)");
      ObjectDelete(0, "Support(Trend)");
     }
   else
     {
      line_res = "Resistance(Trend)";
      line_sup = "Support(Trend)";
      obj_style = OBJ_TREND;
      ObjectDelete(0, "Resistance(Horizontal)");
      ObjectDelete(0, "Support(Horizontal)");
     }
   
   // 高値安値を一度に計算
   int highest_bar = iHighest(_Symbol, 0, MODE_HIGH, calc_bars, 1);
   int lowest_bar = iLowest(_Symbol, 0, MODE_LOW, calc_bars, 1);
   double highest_price = iHigh(_Symbol, 0, highest_bar);
   double lowest_price = iLow(_Symbol, 0, lowest_bar);
   
   // パラメーターの値を直接使用してライン作成
   CreateLine(line_res, highest_price, linecolorres, linewidthres00, highest_bar);
   CreateLine(line_sup, lowest_price, linecolorsup, linewidthsup, lowest_bar);
   
   // 描画更新を強制
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Create a line with specified parameters                         |
//+------------------------------------------------------------------+
void CreateLine(string name, double price, color lineColor, int width, int bar_index)
  {
   // 既存のラインを削除
   ObjectDelete(0, name);
   
   datetime time1 = iTime(_Symbol, 0, bar_index);
   datetime time2 = iTime(_Symbol, 0, 1);
   
   if(ObjectCreate(0, name, obj_style, 0, time1, price, time2, price))
     {
      // パラメーターの値を直接設定
      ObjectSetInteger(0, name, OBJPROP_COLOR, lineColor);
      ObjectSetInteger(0, name, OBJPROP_STYLE, STYLE_SOLID);
      ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, true);
      ObjectSetInteger(0, name, OBJPROP_SELECTED, true);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_ZORDER, 0);
      ObjectSetInteger(0, name, OBJPROP_RAY_LEFT, true);
      ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, true);
     }
  }

//+------------------------------------------------------------------+
//| Restore object state from saved data                           |
//+------------------------------------------------------------------+
void RestoreObjectState()
  {
   if(obj_state == "") return;
   
   // Parse saved state
   string states[];
   int count = StringSplit(obj_state, ',', states);
   
   if(count >= 13)
     {
      int yb = (int)StringToInteger(states[0]);
      int bb = (int)StringToInteger(states[1]);
      int rb = (int)StringToInteger(states[2]);
      int bl = (int)StringToInteger(states[3]);
      int rl = (int)StringToInteger(states[4]);
      int blw = (int)StringToInteger(states[5]);
      int rlw = (int)StringToInteger(states[6]);
      int blc = (int)StringToInteger(states[7]);
      int rlc = (int)StringToInteger(states[8]);
      int px = (int)StringToInteger(states[9]);
      int py = (int)StringToInteger(states[10]);
      
      // Restore button states
      RestoreButtonStates(yb, bb, rb);
      
      // Restore line properties
      RestoreLineProperties(bl, rl, blw, rlw, blc, rlc);
      
      // Restore panel position
      RestorePanelPosition(px, py);
     }
  }

//+------------------------------------------------------------------+
//| Restore button states                                           |
//+------------------------------------------------------------------+
void RestoreButtonStates(int yb, int bb, int rb)
  {
   if(yb == 1 && ObjectFind(0, "Yellow_ALbTn") >= 0)
     {
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_STATE, 1);
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_BGCOLOR, C'180,90,0');
      ObjectSetString(0, "Yellow_ALbTn", OBJPROP_TEXT, "ON");
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_COLOR, clrWhite);
      AL_cl = 1;
     }
   
   if(bb == 0 && ObjectFind(0, "Blue_ALbTn") >= 0)
     {
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_STATE, 0);
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_BGCOLOR, C'248,248,248');
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_COLOR, C'80,80,80');
      ObjectSetString(0, "Blue_ALbTn", OBJPROP_TEXT, "OFF");
      ObjectDelete(0, line_res);
      RL_cl = 1;
     }
   
   if(rb == 0 && ObjectFind(0, "Red_ALbTn") >= 0)
     {
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_STATE, 0);
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_BGCOLOR, C'248,248,248');
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_COLOR, C'80,80,80');
      ObjectSetString(0, "Red_ALbTn", OBJPROP_TEXT, "OFF");
      ObjectDelete(0, line_sup);
      SL_cl = 1;
     }
  }

//+------------------------------------------------------------------+
//| Restore line properties                                         |
//+------------------------------------------------------------------+
void RestoreLineProperties(int bl, int rl, int blw, int rlw, int blc, int rlc)
  {
   // アラート状態のみ復元（色と太さは常にパラメーターを使用）
   if(bl != 0 && ObjectFind(0, line_res) >= 0)
     {
      ObjectSetInteger(0, line_res, OBJPROP_STYLE, bl);
      ObjectSetInteger(0, line_res, OBJPROP_WIDTH, line_width_res01);
      res_alert_count = 1;
     }
   
   if(rl != 0 && ObjectFind(0, line_sup) >= 0)
     {
      ObjectSetInteger(0, line_sup, OBJPROP_STYLE, rl);
      ObjectSetInteger(0, line_sup, OBJPROP_WIDTH, line_width_sup01);
      sup_alert_count = 1;
     }
  }

//+------------------------------------------------------------------+
//| Restore panel position                                          |
//+------------------------------------------------------------------+
void RestorePanelPosition(int px, int py)
  {
   if(px != 0 && py != 0)
     {
      // パネル位置を検証
      int chart_width = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
      int chart_height = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS);
      
      // 有効な位置かチェック
      if(px > 10 && px < chart_width - 200 && py > 10 && py < chart_height - 200)
        {
         panel_x = px;
         panel_y = py;
         
         if(ObjectFind(0, "panel_ALbTn") >= 0)
           {
            ObjectSetInteger(0, "panel_ALbTn", OBJPROP_XDISTANCE, px);
            ObjectSetInteger(0, "panel_ALbTn", OBJPROP_YDISTANCE, py + 9);
           }
         
         if(ObjectFind(0, "ALController") >= 0)
           {
            ObjectSetInteger(0, "ALController", OBJPROP_XDISTANCE, px + (X_Distance * 4));
            ObjectSetInteger(0, "ALController", OBJPROP_YDISTANCE, py + (Y_Distance * 4));
           }
         
         for(int i = 0; i < ArraySize(button_name); i++)
           {
            if(ObjectFind(0, button_name[i]) >= 0)
              {
               int x_pos = px - (X_Distance * botton_Xdist[i]);
               int y_pos = py - (Y_Distance * botton_Ydist[i]);
               
               ObjectSetInteger(0, button_name[i], OBJPROP_XDISTANCE, x_pos);
               ObjectSetInteger(0, button_name[i], OBJPROP_YDISTANCE, y_pos);
              }
           }
        }
     }
  }

//+------------------------------------------------------------------+
//| Handle line property changes                                    |
//+------------------------------------------------------------------+
void HandleLineChanges(int chart_id, string sparam)
  {
   // ユーザーが手動でラインの太さを変更した場合のみ内部変数を更新
   if(chart_id == CHARTEVENT_OBJECT_CHANGE && sparam == line_res)
     {
      if(res_alert_count == 0)
        {
         line_width_res00 = (int)ObjectGetInteger(0, sparam, OBJPROP_WIDTH);
        }
     }
   
   if(chart_id == CHARTEVENT_OBJECT_CHANGE && sparam == line_sup)
     {
      if(sup_alert_count == 0)
        {
         line_width_sup00 = (int)ObjectGetInteger(0, sparam, OBJPROP_WIDTH);
        }
     }
  }

//+------------------------------------------------------------------+
//| Handle button clicks                                            |
//+------------------------------------------------------------------+
void HandleButtonClicks(int chart_id, string sparam)
  {
   if(chart_id != CHARTEVENT_OBJECT_CLICK) return;
   
   // Handle individual button clicks
   if(sparam == "Yellow_ALbTn")
     {
      HandleAlertButton();
     }
   else if(sparam == "Blue_ALbTn")
     {
      HandleResistanceButton();
     }
   else if(sparam == "Red_ALbTn")
     {
      HandleSupportButton();
     }
   else if(sparam == "Rst_ALbTn")
     {
      HandleResetButton();
     }
   else if(StringFind(sparam, line_res) == 0 && res_alert_count != 0)
     {
      if(ObjectFind(0, line_res) >= 0)
        {
         ObjectSetInteger(0, line_res, OBJPROP_STYLE, STYLE_SOLID);
         ObjectSetInteger(0, line_res, OBJPROP_WIDTH, line_width_res00);
         res_alert_count = 0;
         ChartRedraw();
        }
     }
   else if(StringFind(sparam, line_sup) == 0 && sup_alert_count != 0)
     {
      if(ObjectFind(0, line_sup) >= 0)
        {
         ObjectSetInteger(0, line_sup, OBJPROP_STYLE, STYLE_SOLID);
         ObjectSetInteger(0, line_sup, OBJPROP_WIDTH, line_width_sup00);
         sup_alert_count = 0;
         ChartRedraw();
        }
     }
  }

//+------------------------------------------------------------------+
//| Handle alert button                                             |
//+------------------------------------------------------------------+
void HandleAlertButton()
  {
   if(ObjectFind(0, "Yellow_ALbTn") < 0) return;
   
   AL_cl++;
   
   if(AL_cl == 1)
     {
      ObjectSetString(0, "Yellow_ALbTn", OBJPROP_TEXT, "ON");
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_BGCOLOR, C'180,90,0');
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_COLOR, clrWhite);
     }
   else if(AL_cl == 2)
     {
      ObjectSetString(0, "Yellow_ALbTn", OBJPROP_TEXT, "OFF");
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_BGCOLOR, C'248,248,248');
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_COLOR, C'80,80,80');
      AL_cl = 0;
     }
   
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Handle resistance button                                        |
//+------------------------------------------------------------------+
void HandleResistanceButton()
  {
   if(ObjectFind(0, "Blue_ALbTn") < 0) return;
   
   RL_cl++;
   if(RL_cl == 1)
     {
      ObjectSetString(0, "Blue_ALbTn", OBJPROP_TEXT, "OFF");
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_BGCOLOR, C'248,248,248');
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_COLOR, C'80,80,80');
      ObjectDelete(0, "Resistance(Trend)");
      ObjectDelete(0, "Resistance(Horizontal)");
      res_alert_count = 0;
     }
   else if(RL_cl == 2)
     {
      ObjectSetString(0, "Blue_ALbTn", OBJPROP_TEXT, "ON");
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_BGCOLOR, line_color_res);
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_COLOR, clrWhite);
      
      int bars_visible = (int)ChartGetInteger(0, CHART_VISIBLE_BARS);
      int calc_bars = MathMin(bars_visible / 3, 100);
      int highest_bar = iHighest(_Symbol, 0, MODE_HIGH, calc_bars, 1);
      double highest_price = iHigh(_Symbol, 0, highest_bar);
      
      // パラメーターの値を直接使用
      CreateLine(line_res, highest_price, linecolorres, linewidthres00, highest_bar);
      
      RL_cl = 0;
      ChartRedraw();
     }
  }

//+------------------------------------------------------------------+
//| Handle support button                                           |
//+------------------------------------------------------------------+
void HandleSupportButton()
  {
   if(ObjectFind(0, "Red_ALbTn") < 0) return;
   
   SL_cl++;
   if(SL_cl == 1)
     {
      ObjectSetString(0, "Red_ALbTn", OBJPROP_TEXT, "OFF");
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_BGCOLOR, C'248,248,248');
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_COLOR, C'80,80,80');
      ObjectDelete(0, "Support(Trend)");
      ObjectDelete(0, "Support(Horizontal)");
      sup_alert_count = 0;
     }
   else if(SL_cl == 2)
     {
      ObjectSetString(0, "Red_ALbTn", OBJPROP_TEXT, "ON");
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_BGCOLOR, line_color_sup);
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_COLOR, clrWhite);
      
      int bars_visible = (int)ChartGetInteger(0, CHART_VISIBLE_BARS);
      int calc_bars = MathMin(bars_visible / 3, 100);
      int lowest_bar = iLowest(_Symbol, 0, MODE_LOW, calc_bars, 1);
      double lowest_price = iLow(_Symbol, 0, lowest_bar);
      
      // パラメーターの値を直接使用
      CreateLine(line_sup, lowest_price, linecolorsup, linewidthsup, lowest_bar);
      
      SL_cl = 0;
      ChartRedraw();
     }
  }

//+------------------------------------------------------------------+
//| Handle reset button                                             |
//+------------------------------------------------------------------+
void HandleResetButton()
  {
   // Delete on/off buttons
   int total = ObjectsTotal(0);
   for(int i = total - 1; i >= 0; i--)
     {
      string ObjName = ObjectName(0, i);
      if(StringFind(ObjName, "Yellow") == 0 || 
         StringFind(ObjName, "Blue") == 0 || 
         StringFind(ObjName, "Red") == 0)
        {
         ObjectDelete(0, ObjName);
        }
     }
   
   // Delete lines
   ObjectDelete(0, "Support(Trend)");
   ObjectDelete(0, "Support(Horizontal)");
   ObjectDelete(0, "Resistance(Trend)");
   ObjectDelete(0, "Resistance(Horizontal)");
   
   // Reset counters
   AL_cl = 0;
   RL_cl = 0;
   SL_cl = 0;
   RS_cl = 0;
   res_alert_count = 0;
   sup_alert_count = 0;
   
   // Recreate buttons
   RecreateButtons();
   
   // Recreate lines
   CreateSupportResistanceLines();
   
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Recreate buttons after reset                                   |
//+------------------------------------------------------------------+
void RecreateButtons()
  {
   for(int i = 1; i < 4; i++)
     {
      int x_pos = panel_x - (X_Distance * botton_Xdist[i]);
      int y_pos = panel_y - (Y_Distance * botton_Ydist[i]);
      
      if(i == 1)
        {
         create_button(button_name[i], button_text[i], x_pos, y_pos, button_Xsize[i], button_Ysize[i]);
         ObjectSetString(0, button_name[i], OBJPROP_FONT, "Segoe UI");
         ObjectSetInteger(0, button_name[i], OBJPROP_FONTSIZE, UI_FontSize);
        }
      else if(i == 2)
        {
         // レジスタンスボタン - パラメーターの色を直接使用
         create_button(button_name[i], button_text[i], x_pos, y_pos, button_Xsize[i], button_Ysize[i]);
         ObjectSetString(0, button_name[i], OBJPROP_FONT, "Segoe UI");
         ObjectSetInteger(0, button_name[i], OBJPROP_FONTSIZE, UI_FontSize);
         ObjectSetInteger(0, button_name[i], OBJPROP_BGCOLOR, linecolorres);
         ObjectSetInteger(0, button_name[i], OBJPROP_STATE, true);
         ObjectSetInteger(0, button_name[i], OBJPROP_COLOR, clrWhite);
        }
      else if(i == 3)
        {
         // サポートボタン - パラメーターの色を直接使用
         create_button(button_name[i], button_text[i], x_pos, y_pos, button_Xsize[i], button_Ysize[i]);
         ObjectSetString(0, button_name[i], OBJPROP_FONT, "Segoe UI");
         ObjectSetInteger(0, button_name[i], OBJPROP_FONTSIZE, UI_FontSize);
         ObjectSetInteger(0, button_name[i], OBJPROP_BGCOLOR, linecolorsup);
         ObjectSetInteger(0, button_name[i], OBJPROP_STATE, true);
         ObjectSetInteger(0, button_name[i], OBJPROP_COLOR, clrWhite);
        }
     }
  }

//+------------------------------------------------------------------+
//| Handle object selection                                         |
//+------------------------------------------------------------------+
void HandleObjectSelection(int chart_id)
  {
   if(chart_id == CHARTEVENT_OBJECT_CLICK)
     {
      int total = ObjectsTotal(0);
      for(int i = total - 1; i >= 0; i--)
        {
         string ObjName = ObjectName(0, i);
         
         // パネル以外のUI要素は選択不可にする
         if(StringFind(ObjName, "panel_ALbTn") != 0 &&
            (StringFind(ObjName, "ALbTn") >= 0 || StringFind(ObjName, "ALController") >= 0))
           {
            ObjectSetInteger(0, ObjName, OBJPROP_SELECTABLE, false);
            ObjectSetInteger(0, ObjName, OBJPROP_SELECTED, false);
           }
         
         // 特定のボタンの状態をリセット
         if(StringFind(ObjName, "panel_ALbTn") == 0 ||
            StringFind(ObjName, "LJP_ALbTn") == 0 ||
            StringFind(ObjName, "Alt_ALbTn") == 0 ||
            StringFind(ObjName, "Rss_ALbTn") == 0 ||
            StringFind(ObjName, "Spt_ALbTn") == 0)
           {
            ObjectSetInteger(0, ObjName, OBJPROP_STATE, false);
           }
        }
     }
  }

//+------------------------------------------------------------------+
//| Handle delete key press                                         |
//+------------------------------------------------------------------+
void HandleDeleteKey(int chart_id, long lparam)
  {
   if(chart_id == CHARTEVENT_KEYDOWN && lparam == 46)
     {
      int resline = 0, supline = 0;
      
      // Check if lines exist
      int total = ObjectsTotal(0);
      for(int i = total - 1; i >= 0; i--)
        {
         string ObjName = ObjectName(0, i);
         if(StringFind(ObjName, line_res) == 0) resline = 1;
         if(StringFind(ObjName, line_sup) == 0) supline = 1;
        }
      
      // Update button states based on line existence
      if(resline == 0 && ObjectFind(0, "Blue_ALbTn") >= 0)
        {
         int x_pos = panel_x - (X_Distance * botton_Xdist[2]);
         int y_pos = panel_y - (Y_Distance * botton_Ydist[2]);
         
         ObjectDelete(0, "Blue_ALbTn");
         RL_cl = 1;
         create_button(button_name[2], "OFF", x_pos, y_pos, button_Xsize[2], button_Ysize[2]);
         ObjectSetString(0, button_name[2], OBJPROP_FONT, "Segoe UI");
         ObjectSetInteger(0, button_name[2], OBJPROP_FONTSIZE, UI_FontSize);
         ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_BGCOLOR, C'248,248,248');
         ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_COLOR, C'80,80,80');
        }
      
      if(supline == 0 && ObjectFind(0, "Red_ALbTn") >= 0)
        {
         int x_pos = panel_x - (X_Distance * botton_Xdist[3]);
         int y_pos = panel_y - (Y_Distance * botton_Ydist[3]);
         
         ObjectDelete(0, "Red_ALbTn");
         SL_cl = 1;
         create_button(button_name[3], "OFF", x_pos, y_pos, button_Xsize[3], button_Ysize[3]);
         ObjectSetString(0, button_name[3], OBJPROP_FONT, "Segoe UI");
         ObjectSetInteger(0, button_name[3], OBJPROP_FONTSIZE, UI_FontSize);
         ObjectSetInteger(0, "Red_ALbTn", OBJPROP_BGCOLOR, C'248,248,248');
         ObjectSetInteger(0, "Red_ALbTn", OBJPROP_COLOR, C'80,80,80');
        }
      
      // パネルが存在しない場合は再作成
      if(ObjectFind(0, "panel_ALbTn") < 0)
        {
         create_button("panel_ALbTn", "BreakLine", panel_x, panel_y + 9, 160, 32);
         ObjectSetInteger(0, "panel_ALbTn", OBJPROP_STATE, 0);
         ObjectSetInteger(0, "panel_ALbTn", OBJPROP_SELECTABLE, true);
         ObjectSetInteger(0, "panel_ALbTn", OBJPROP_SELECTED, true); // 元に戻す: 移動のため選択状態にする
         ObjectSetInteger(0, "panel_ALbTn", OBJPROP_BGCOLOR, C'29,17,12');
         ObjectSetInteger(0, "panel_ALbTn", OBJPROP_COLOR, clrWhite);
         ObjectSetInteger(0, "panel_ALbTn", OBJPROP_BORDER_COLOR, clrWhite);
         ObjectSetInteger(0, "panel_ALbTn", OBJPROP_ZORDER, 1);
         ObjectSetString(0, "panel_ALbTn", OBJPROP_FONT, "Segoe UI");
         ObjectSetInteger(0, "panel_ALbTn", OBJPROP_FONTSIZE, UI_FontSize);
        }
     }
  }

//+------------------------------------------------------------------+
//| Handle panel interactions                                       |
//+------------------------------------------------------------------+
void HandlePanelInteractions(int chart_id, string sparam)
  {
   if((chart_id == CHARTEVENT_OBJECT_CLICK || chart_id == CHARTEVENT_OBJECT_DRAG) && 
      sparam == "panel_ALbTn")
     {
      // Clean up existing buttons (except panel)
      int total = ObjectsTotal(0);
      for(int i = total - 1; i >= 0; i--)
        {
         string ObjName = ObjectName(0, i);
         if(StringFind(ObjName, "panel_ALbTn") == -1 && 
            (StringFind(ObjName, "ALbTn") >= 0 || StringFind(ObjName, "ALController") >= 0))
           {
            ObjectDelete(0, ObjName);
           }
        }
      
      // パネル位置を更新
      panel_x = (int)ObjectGetInteger(0, "panel_ALbTn", OBJPROP_XDISTANCE);
      panel_y = (int)ObjectGetInteger(0, "panel_ALbTn", OBJPROP_YDISTANCE) - 9;
      
      // パネルの状態を正しく設定
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_BGCOLOR, C'29,17,12');
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_COLOR, clrWhite);
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_BORDER_COLOR, clrWhite);
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_SELECTABLE, true);
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_SELECTED, true); // 移動のため選択状態にする
      ObjectSetInteger(0, "panel_ALbTn", OBJPROP_STATE, false);
      
      // UI を再作成
      CreateUserInterface();
      
      // ボタンの状態を更新
      UpdateButtonStates();
      
      // 描画を更新
      ChartRedraw();
     }
  }

//+------------------------------------------------------------------+
//| Update button states                                            |
//+------------------------------------------------------------------+
void UpdateButtonStates()
  {
   // Update alert button
   if(AL_cl == 1 && ObjectFind(0, "Yellow_ALbTn") >= 0)
     {
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_STATE, 1);
      ObjectSetString(0, "Yellow_ALbTn", OBJPROP_TEXT, "ON");
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_BGCOLOR, C'180,90,0');
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_COLOR, clrWhite);
     }
   else if(ObjectFind(0, "Yellow_ALbTn") >= 0)
     {
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_STATE, 0);
      ObjectSetString(0, "Yellow_ALbTn", OBJPROP_TEXT, "OFF");
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_BGCOLOR, C'248,248,248');
      ObjectSetInteger(0, "Yellow_ALbTn", OBJPROP_COLOR, C'80,80,80');
     }
   
   // Update resistance button - パラメーターの色を直接使用
   if(RL_cl == 1 && ObjectFind(0, "Blue_ALbTn") >= 0)
     {
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_STATE, 0);
      ObjectSetString(0, "Blue_ALbTn", OBJPROP_TEXT, "OFF");
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_BGCOLOR, C'248,248,248');
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_COLOR, C'80,80,80');
     }
   else if(ObjectFind(0, "Blue_ALbTn") >= 0)
     {
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_STATE, 1);
      ObjectSetString(0, "Blue_ALbTn", OBJPROP_TEXT, "ON");
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_BGCOLOR, linecolorres);
      ObjectSetInteger(0, "Blue_ALbTn", OBJPROP_COLOR, clrWhite);
     }
   
   // Update support button - パラメーターの色を直接使用
   if(SL_cl == 1 && ObjectFind(0, "Red_ALbTn") >= 0)
     {
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_STATE, 0);
      ObjectSetString(0, "Red_ALbTn", OBJPROP_TEXT, "OFF");
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_BGCOLOR, C'248,248,248');
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_COLOR, C'80,80,80');
     }
   else if(ObjectFind(0, "Red_ALbTn") >= 0)
     {
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_STATE, 1);
      ObjectSetString(0, "Red_ALbTn", OBJPROP_TEXT, "ON");
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_BGCOLOR, linecolorsup);
      ObjectSetInteger(0, "Red_ALbTn", OBJPROP_COLOR, clrWhite);
     }
  }

//+------------------------------------------------------------------+
//| Process trend line alerts                                       |
//+------------------------------------------------------------------+
void ProcessTrendLineAlerts(int rates_total, const datetime &time[], const double &close[], int limit)
  {
   if(rates_total < 2) return;
   
   // アラートがOFFの場合は処理しない
   if(AL_cl != 1)
     {
      return;
     }
   
   // Resistance trend line alerts
   if((a_select == i0off) && (limit == 1))
     {
      double res_price = ObjectGetValueByTime(0, line_res, time[rates_total-2]);
      if(res_price > 0 && res_price < close[rates_total-2])
        {
         ProcessAlert("Resistance", res_price, close[rates_total-2], "Close", true);
        }
     }
   
   if((a_select == i0on) && (limit == 0))
     {
      double res_price = ObjectGetValueByTime(0, line_res, time[rates_total-1]);
      if(res_price > 0 && res_price <= close[rates_total-1])
        {
         ProcessAlert("Resistance", res_price, close[rates_total-1], "Current", true);
        }
     }
   
   // Support trend line alerts
   if((a_select == i0off) && (limit == 1))
     {
      double sup_price = ObjectGetValueByTime(0, line_sup, time[rates_total-2]);
      if(sup_price > 0 && sup_price > close[rates_total-2])
        {
         ProcessAlert("Support", sup_price, close[rates_total-2], "Close", false);
        }
     }
   
   if((a_select == i0on) && (limit == 0))
     {
      double sup_price = ObjectGetValueByTime(0, line_sup, time[rates_total-1]);
      if(sup_price > 0 && sup_price >= close[rates_total-1])
        {
         ProcessAlert("Support", sup_price, close[rates_total-1], "Current", false);
        }
     }
  }

//+------------------------------------------------------------------+
//| Process horizontal line alerts                                  |
//+------------------------------------------------------------------+
void ProcessHorizontalLineAlerts(int rates_total, const datetime &time[], const double &close[], int limit)
  {
   if(rates_total < 2) return;
   
   // Resistance horizontal line alerts
   if((a_select == i0off) && (limit == 1))
     {
      double res_price = ObjectGetDouble(0, line_res, OBJPROP_PRICE);
      if(res_price > 0 && res_price < close[rates_total-2])
        {
         ProcessAlert("Resistance", res_price, close[rates_total-2], "Close", true);
        }
     }
   
   if((a_select == i0on) && (limit == 0))
     {
      double res_price = ObjectGetDouble(0, line_res, OBJPROP_PRICE);
      if(res_price > 0 && res_price < close[rates_total-1])
        {
         ProcessAlert("Resistance", res_price, close[rates_total-1], "Current", true);
        }
     }
   
   // Support horizontal line alerts
   if((a_select == i0off) && (limit == 1))
     {
      double sup_price = ObjectGetDouble(0, line_sup, OBJPROP_PRICE);
      if(sup_price > 0 && sup_price > close[rates_total-2])
        {
         ProcessAlert("Support", sup_price, close[rates_total-2], "Close", false);
        }
     }
   
   if((a_select == i0on) && (limit == 0))
     {
      double sup_price = ObjectGetDouble(0, line_sup, OBJPROP_PRICE);
      if(sup_price > 0 && sup_price > close[rates_total-1])
        {
         ProcessAlert("Support", sup_price, close[rates_total-1], "Current", false);
        }
     }
  }

//+------------------------------------------------------------------+
//| Process alert                                                   |
//+------------------------------------------------------------------+
void ProcessAlert(string lineType, double linePrice, double currentPrice, string priceType, bool isResistance)
  {
   if(AL_cl != 1)
     {
      return;
     }
   
   if(isResistance && res_alert_count == 0)
     {
      if(ObjectFind(0, line_res) >= 0)
        {
         ObjectSetInteger(0, line_res, OBJPROP_STYLE, line_style);
         ObjectSetInteger(0, line_res, OBJPROP_WIDTH, line_width_res01);
        }
      
      Alert(_Symbol + "(" + lineType + " Line) [" + DoubleToString(linePrice, 5) + "]\n\n",
            priceType + " price broke " + lineType + " line.\n\n",
            "Set Price = [" + DoubleToString(linePrice, 5) + "]\n\n",
            priceType + " Price = [" + DoubleToString(currentPrice, 5) + "]\n\n");
      
      if(e_mail == 1)
        {
         string title = _Symbol + "(" + lineType + " Line)";
         string text = priceType + " price broke " + DoubleToString(linePrice, 5) + ".";
         SendMail(title, text);
        }
      
      if(push_alert == 1)
        {
         SendNotification(_Symbol + "(" + lineType + " Line)\n" +
                         priceType + " price broke " + DoubleToString(linePrice, 5) + ".");
        }
      
      res_alert_count++;
     }
   else if(!isResistance && sup_alert_count == 0)
     {
      if(ObjectFind(0, line_sup) >= 0)
        {
         ObjectSetInteger(0, line_sup, OBJPROP_STYLE, line_style);
         ObjectSetInteger(0, line_sup, OBJPROP_WIDTH, line_width_sup01);
        }
      
      Alert(_Symbol + "(" + lineType + " Line) [" + DoubleToString(linePrice, 5) + "]\n\n",
            priceType + " price broke " + lineType + " line.\n\n",
            "Set Price = [" + DoubleToString(linePrice, 5) + "]\n\n",
            priceType + " Price = [" + DoubleToString(currentPrice, 5) + "]\n\n");
      
      if(e_mail == 1)
        {
         string title = _Symbol + "(" + lineType + " Line)";
         string text = priceType + " price broke " + DoubleToString(linePrice, 5) + ".";
         SendMail(title, text);
        }
      
      if(push_alert == 1)
        {
         SendNotification(_Symbol + "(" + lineType + " Line)\n" +
                         priceType + " price broke " + DoubleToString(linePrice, 5) + ".");
        }
      
      sup_alert_count++;
     }
  }

//+------------------------------------------------------------------+
//| Create button function                                          |
//+------------------------------------------------------------------+
void create_button(string name, string text, int x, int y, int X, int Y)
  {
   if(ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0))
     {
      ObjectSetInteger(0, name, OBJPROP_COLOR, C'80,80,80');
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
      ObjectSetInteger(0, name, OBJPROP_SELECTED, false);
      ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, name, OBJPROP_ZORDER, 0);
      ObjectSetString(0, name, OBJPROP_TEXT, text);
      ObjectSetString(0, name, OBJPROP_FONT, "Segoe UI");
      ObjectSetInteger(0, name, OBJPROP_FONTSIZE, UI_FontSize);
      ObjectSetInteger(0, name, OBJPROP_CORNER, 3); // Bottom Right
      ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
      ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
      ObjectSetInteger(0, name, OBJPROP_XSIZE, X);
      ObjectSetInteger(0, name, OBJPROP_YSIZE, Y);
      ObjectSetInteger(0, name, OBJPROP_BGCOLOR, C'248,248,248');
      ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, visible_time);
      
      // セレクタブル設定
      bool selectable = (name == "panel_ALbTn" || name == "Rst_ALbTn" || name == "Yellow_ALbTn" || name == "Blue_ALbTn" || name == "Red_ALbTn");
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, selectable);
     }
  }

//+------------------------------------------------------------------+