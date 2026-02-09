//+------------------------------------------------------------------+
//|                                               GOLD0209)Slave.mq5 |
//|                                  Copyright 2026, MetaQuotes Ltd. |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+


#property copyright "@2025"
#property link      "email : d.h.purwahono@gmail.com"
#property version   "1.01"
#property description "High n Low Price (converted to MT5)"
#property strict
#property script_show_inputs

#include <Trade/Trade.mqh>
#include <SISTEM_ORDER_NoMagic.mqh>
#include <SISTEM_DASHBOARD.mqh>
#include <SISTEM_LISENSI.mqh>
#include <SLAVE_GLOBAL_TRIGGER_V3.mqh>

#include <SLAVE_GLOBAL_TRIGGER_V3.mqh>

CTrade trade;
CGlobalTrigger globalTrigger;  // Wajib: instance class

//+------------------------------------------------------------------+
//| INPUT VARIABLES                                                  |
//+------------------------------------------------------------------+
input string infoLisensi   = "------- LISENSI FOR -------";
input string NamaPengguna  = "Gratis Untuk Demo";
input int    NomerAkun     = 0;

input string infoTrade     = "------- SETUP TRADE -------";
input double LotAwal       = 0.01;
input double PengaliLot    = 2;
input double TargetProfit_Poin = 1250;
input double JarakMartingale   = 750;
input double JarakStopLoss     = 0;
input int    NomorUnikMagic    = 0;
input int    maksimalSlip      = 3;
input int    pointDigit        = 100;

input string infoSecure    = "------- SETUP SECURE -------";
input double ProfitAmankan = 87;
input int    JumlahOrderUntukAmankan = 6;
input int    MaksimalOrder  = 10;
input bool   HentikanTrading = false;
input bool   BukaPosisiBuy   = true;
input bool   BukaPosisiSell  = true;
input bool   AktifkanMartingaleBuy  = true;
input bool   AktifkanMartingaleSell = true;
input bool   OrderBerlanjut   = false;

input string usdjpy = "USDJPY";
input string eurusd = "EURUSD";
input string eurjpy = "EURJPY";
input string gbpusd = "GBPUSD";

input string infoNotes  = "------- SETUP NOTES -------";
input bool   ShoInfo    = false;
input string Koment     = "MT01";
input string python_telegramfiletxt = "telegram_message_USDJPY.txt";
input string NotifikasiKoment = "VPS01_MT01";
input string group_telegram   = "-1002858630888";

input color  WarnaTeks   = clrBlack;
input color  WarnaBorder = clrOrange;

//--- Input parameters untuk Global Trigger (TAMBAHAN BARU)
input bool     UseGlobalFilter = true;           // Aktifkan filter global
input bool     RequireTrigger  = false;          // Wajib menunggu trigger?
input string   MonitorSymbol   = "GOLD";       // Symbol yang dimonitor
input bool     BlockIfMaxReached = true;         // Block jika max tercapai
input int      MaxGlobalBuy    = 2;              // Max buy global
input int      MaxGlobalSell   = 5;              // Max sell global
input bool     ShowTriggerLog  = true;           // Tampilkan log trigger
input int      TriggerReadInterval = 1;          // Baca file setiap (detik)
input int      LevelTrigerMaster = 9;          // Pemicu Bukaan MAster

//+------------------------------------------------------------------+
//| GLOBAL VARIABLES                                                 |
//+------------------------------------------------------------------+
double titikHarga;
string NomorTelepon = "081327029776";

static bool sedangBukaOrderBuy  = false;
static bool sedangBukaOrderSell = false;
static bool orderInProgressBuy = false;
static bool orderInProgressSell = false;


bool HentikanTradingFlag = false;

int PosisiLabel = 0;
int RataBaris   = ALIGN_RIGHT;
int LabelX      = 20;
int LabelY      = 25;
int LinePlus    = 15;
int pairDigits  = 3;

int stopLevel = 0;

// Waktu tracking
datetime WaktuGagalOrderSell = 0;
bool sudahGagalOrderBuy  = false;
bool sudahGagalOrderSell = false;

datetime WaktuTerakhirOrderBuy  = 0;
datetime WaktuTerakhirOrderSell = 0;

// Telegram
string my_token   = "7454553070:AAE24JsWdPFF5X7gO6EmJBDtv9GlQGm2Uj0";
string my_chat_id = group_telegram;

// --- proteksi anti-spam / lock ---
datetime lastTradeTimeBuy  = 0;   // waktu trade terakhir untuk BUY
datetime lastTradeTimeSell = 0;   // waktu trade terakhir untuk SELL
int      tradeCooldownSec  = 5;   // cooldown minimal (detik) setelah open/close sebelum boleh trade lagi
datetime lastTickProcessed = 0;   // mencegah multiple actions di satu tick


// Blink effect variables
int BlinkStep01 = 0;
int BlinkCounter01 = 0;
int BlinkStep02 = 0;
int BlinkCounter02 = 0;

color CurrentBlinkColor01 = clrLime;
color CurrentBlinkColor02 = clrGold;

// Blink color arrays
color BlinkColors01[] =
{
    clrLime, clrRed, clrBlue, clrYellow, clrMagenta,
    clrCyan, clrOrange, clrPink, clrAqua, clrGold
};

color BlinkColors02[] =
{
    clrDarkBlue, clrBlue, clrDeepSkyBlue, clrSkyBlue, clrLightBlue, clrLightCyan
};

string kumpulanNamaAkun = "AccConf.txt";

double            m_buyProfit;      // Profit dari posisi Buy terakhir
double            m_sellProfit;     // Profit dari posisi Sell terakhir


//+------------------------------------------------------------------+
//| INIT                                                             |
//+------------------------------------------------------------------+
int OnInit()
{
   //===========================
      string license_file = "AccConf.txt";
   int license_key = 123;
   bool shutdown_on_fail = true;
   
   // Untuk DEMO, gunakan file berbeda
   if(AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO)
   {
      license_file = "AccConf_Demo.txt";
      shutdown_on_fail = false; // Jangan matikan EA jika gagal
   }
   
   if(!ValidateLicense(license_file, license_key, shutdown_on_fail))
   {
      if(shutdown_on_fail) return(INIT_FAILED);
   }
   //===========================
    EventSetMillisecondTimer(500);

    titikHarga = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
    int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);

    if (digits == 5 || digits == 3)
    {
        titikHarga *= pointDigit;
        MaksimalSlip *= 10;
    }

    PrintFormat("Lisensi EA Untuk : %s - %s", NamaPengguna, __FILE__);

    stopLevel = (int)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);

    double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

    if (lotStep >= 1.0)      DigitLot = 0;
    else if (lotStep >= 0.1) DigitLot = 1;
    else if (lotStep >= 0.01)DigitLot = 2;
    else                     DigitLot = 3;
   // ============================================================
   // 1. INITIALIZE GLOBAL TRIGGER (TEMPATKAN DI SINI!)
   // ============================================================
   if(UseGlobalFilter)
   {
      // Configure global trigger
      GlobalTriggerConfig config;
      config.targetSymbol = MonitorSymbol;
      config.blockIfMaxReached = BlockIfMaxReached;
      config.maxGlobalBuy = MaxGlobalBuy;
      config.maxGlobalSell = MaxGlobalSell;
      config.showDebugLog = ShowTriggerLog;
      config.readInterval = TriggerReadInterval;
      
      // Set konfigurasi dan initialize
      globalTrigger.SetConfig(config);
      globalTrigger.Initialize();
      
      Print("✅ Global Trigger Initialized");
      Print("   Monitoring Symbol: ", MonitorSymbol);
      Print("   Max Buy: ", MaxGlobalBuy, " | Max Sell: ", MaxGlobalSell);
      Print("   Block if Max: ", (BlockIfMaxReached ? "YES" : "NO"));
      Print("   Require Trigger: ", (RequireTrigger ? "YES" : "NO"));
   }
   else
   {
      Print("⚠️ Global Filter DISABLED - Trading tanpa filter global");
   }
   
   // ============================================================
   // 2. INITIALIZE TRADE OBJECT (existing code)
   // ============================================================
   trade.SetExpertMagicNumber(12345);
   
   // ============================================================
   // 3. LAIN-LAIN (existing initialization)
   // ============================================================
   Print("===============================================");
   Print("EA Utama Initialized");
   Print("Symbol: ", _Symbol);
   Print("Lot Size: ", LotAwal);
   Print("Use Global Filter: ", (UseGlobalFilter ? "YES" : "NO"));
   Print("===============================================");
    return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| DEINIT                                                           |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   if(UseGlobalFilter)
   {
      Print("Global Trigger Status:");
      Print("  Last Buy: ", globalTrigger.GetGlobalBuy(), "/", globalTrigger.GetMaxGlobalBuy());
      Print("  Last Sell: ", globalTrigger.GetGlobalSell(), "/", globalTrigger.GetMaxGlobalSell());
   }
   Print("===============================================");
    EventKillTimer();
    ObjectsDeleteAll(0, -1, OBJ_LABEL);


}

//+------------------------------------------------------------------+
//| ONTICK                                                           |
//+------------------------------------------------------------------+
void OnTick()
{
      // ============================================================
   // 1. PROCESS GLOBAL TRIGGER DATA (TEMPATKAN DI AWAL OnTick!)
   // ============================================================
   if(UseGlobalFilter)
   {
      globalTrigger.Process();
      
      // Optional: Periodic status log (setiap 30 detik)
      static datetime lastStatusLog = 0;
      if(TimeCurrent() - lastStatusLog > 30 && ShowTriggerLog)
      {
         Print("=== GLOBAL FILTER STATUS [", MonitorSymbol, "] ===");
         Print("Buy: ", globalTrigger.GetGlobalBuy(), "/", MaxGlobalBuy, 
               " | Allowed: ", (globalTrigger.IsBuyAllowed() ? "YES" : "NO"),
               " | Triggered: ", (globalTrigger.IsBuyTriggered() ? "YES" : "NO"));
         Print("Sell: ", globalTrigger.GetGlobalSell(), "/", MaxGlobalSell,
               " | Allowed: ", (globalTrigger.IsSellAllowed() ? "YES" : "NO"),
               " | Triggered: ", (globalTrigger.IsSellTriggered() ? "YES" : "NO"));
         Print("Data Age: ", globalTrigger.GetDataAge(), " seconds");
         Print("================================================");
         lastStatusLog = TimeCurrent();
      }
   }
   
   // ============================================================
   // 2. CHECK IF WE CAN TRADE BASED ON GLOBAL CONDITIONS
   // ============================================================
   bool canTradeBuy = true;
   bool canTradeSell = true;
   
   if(UseGlobalFilter)
   {
      // Filter dasar: cek apakah diperbolehkan trade
      canTradeBuy = globalTrigger.IsBuyAllowed();
      canTradeSell = globalTrigger.IsSellAllowed();
      
      // Jika require trigger, cek juga trigger status
      if(RequireTrigger)
      {
         canTradeBuy = canTradeBuy && globalTrigger.IsBuyTriggered();
         canTradeSell = canTradeSell && globalTrigger.IsSellTriggered();
      }
   }
   
   int jumlahBuyMaster = globalTrigger.GetJumlahOrderBuyMaster();
   int jumlahSellMaster = globalTrigger.GetJumlahOrderSellMaster();
   double profitBuyMaster = globalTrigger.GetJumlahProfitBuyMaster();
   double profitSellMaster = globalTrigger.GetJumlahProfitSellMaster();
   
   int tiket = -1;
   double JumlahSemuaProfitBerjalan = HitungProfitBerjalan(0);
   double JumlahProfitBuyBerjalan = HitungProfitBerjalan(ORDER_TYPE_BUY) - (2 * HitungKomisiBerjalan(ORDER_TYPE_BUY));
   double JumlahProfitSellBerjalan = HitungProfitBerjalan(ORDER_TYPE_SELL) - (2 * HitungKomisiBerjalan(ORDER_TYPE_SELL));
   double JumlahProfitBuySellBerjalan = JumlahProfitBuyBerjalan + JumlahProfitSellBerjalan;
   
   // Hitung level-level harga berdasarkan bulanan dan mingguan
   double HighBulanLalu = iHigh(NULL, PERIOD_MN1, 1);
   double LowBulanLalu = iLow(NULL, PERIOD_MN1, 1);
   double RangeBulanLalu = (HighBulanLalu - LowBulanLalu);
   double LevelAtasBulan = HighBulanLalu + RangeBulanLalu;
   double LevelBawahBulan = LowBulanLalu - RangeBulanLalu;

   double HighMingguLalu = iHigh(NULL, PERIOD_W1, 1);
   double LowMingguLalu = iLow(NULL, PERIOD_W1, 1);
   double RangeMingguLalu = (HighMingguLalu - LowMingguLalu);
   double LevelAtasMinggu = HighMingguLalu + RangeMingguLalu;
   double LevelBawahMinggu = LowMingguLalu - RangeMingguLalu;
   
   double HighHariLalu = iHigh(NULL, PERIOD_D1, 1);
   double LowHariLalu = iLow(NULL, PERIOD_D1, 1);
   double RangeHariLalu = (HighHariLalu - LowHariLalu);
   double LevelAtasHari = HighHariLalu + RangeHariLalu;
   double LevelBawahHari = LowHariLalu - RangeHariLalu;
   
   double High4JamLalu = iHigh(NULL, PERIOD_H4, 1);
   double Low4JamLalu = iLow(NULL, PERIOD_H4, 1);
   double Range4JamLalu = (High4JamLalu - Low4JamLalu);
   double LevelAtas4Jam = High4JamLalu + Range4JamLalu;
   double LevelBawah4Jam = Low4JamLalu - Range4JamLalu;
   
       // --- Faktor TP ---
    double offsetPoin    = TargetProfit_Poin/20 * titikHarga;
    double faktorTP_09   = TargetProfit_Poin * titikHarga;
    double faktorTP_18   = TargetProfit_Poin * 2  * titikHarga;

    // --- Target BUY ---
    double hargaBuyAkhir = HargaOrderTerakhir(ORDER_TYPE_BUY);

    double targetHargaBuy01 = (hargaBuyAkhir + RangeBulanLalu )  - offsetPoin;
    double targetHargaBuy02 = (hargaBuyAkhir + RangeMingguLalu) - offsetPoin;
    double targetHargaBuy03 = (hargaBuyAkhir + RangeHariLalu) - offsetPoin;
    double targetHargaBuy04 = (hargaBuyAkhir + faktorTP_18) - offsetPoin;
    double targetHargaBuy05 = (hargaBuyAkhir + faktorTP_09)  - offsetPoin;

    // --- Target SELL ---
    double hargaSellAkhir = HargaOrderTerakhir(ORDER_TYPE_SELL);

    double targetHargaSell01 = (hargaSellAkhir - RangeBulanLalu)  + offsetPoin;
    double targetHargaSell02 = (hargaSellAkhir - RangeMingguLalu) + offsetPoin;
    double targetHargaSell03 = (hargaSellAkhir - RangeHariLalu) + offsetPoin;
    double targetHargaSell04 = (hargaSellAkhir - faktorTP_18)  + offsetPoin;
    double targetHargaSell05 = (hargaSellAkhir - faktorTP_09)  + offsetPoin;


    // kosong — kamu bisa isi logika order
    
    //+--------------------------------------------------------------------------------------------------------+
//| Fungsi untuk pengaturan menentukan menutup order Buy                                                   |
//+---------------------------------------------------------------------------------------------Mulai------+
//--- Kondisi menutup order buy 01

//+------------------------------------------------------------------+
//| KONDISI MENUTUP ORDER BUY (MT5 VERSION)                          |
//+------------------------------------------------------------------+

double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);

// --- hitung target harga

// --- kondisi awal close BUY 01
if (  JumlahOrder(ORDER_TYPE_BUY) == 1 && 
      JumlahProfitBuyBerjalan > 10 && 
      bid >= targetHargaBuy04)
{
    Sleep(5000);  // jeda 5 detik

    int percobaan = 0;

    while (JumlahOrder(ORDER_TYPE_BUY) == 1 && 
           JumlahProfitBuyBerjalan > 10 && 
           bid >= targetHargaBuy04 && 
           percobaan < 3)
    {
        percobaan++;

        // MT5: trade allowed check
        if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
        {
            TutupOrderDenganPengecekan(ORDER_TYPE_BUY, 100, "");
            break;

            Print(
                " Cek kondisi awal close BUY 01: JumlahOrder(BUY)=" , JumlahOrder(ORDER_TYPE_BUY),
                ", ProfitBuyBerjalan=" , JumlahProfitBuyBerjalan,
                ", Bid=" , bid,
                ", (hargaBuyAkhir + RangeBulanLalu )=" , targetHargaBuy01
            );
        }
    }

    if (percobaan >= 3)
    {
        TampilkanPeringatan("order", "Kondisi tidak terpenuhi setelah pengecekan ulang.");
    }
}

// --- kondisi awal close BUY 02
if (  JumlahOrder(ORDER_TYPE_BUY) == 2 && 
      JumlahProfitBuyBerjalan > 10 && 
      bid >= targetHargaBuy04)
{
    Sleep(5000);  // jeda 5 detik

    int percobaan = 0;

    while (JumlahOrder(ORDER_TYPE_BUY) == 2 && 
           JumlahProfitBuyBerjalan > 10 && 
           bid >= targetHargaBuy04 && 
           percobaan < 3)
    {
        percobaan++;

        // MT5: trade allowed check
        if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
        {
            TutupOrderDenganPengecekan(ORDER_TYPE_BUY, 100, "");
            break;

            Print(
                "Cek kondisi awal close BUY 02: JumlahOrder(BUY)=" , JumlahOrder(ORDER_TYPE_BUY),
                ", ProfitBuyBerjalan=" , JumlahProfitBuyBerjalan,
                ", Bid=" , bid,
                ", (hargaBuyAkhir + RangeMingguLalu) = " , targetHargaBuy02
            );
        }
    }

    if (percobaan >= 3)
    {
        TampilkanPeringatan("order", "Kondisi tidak terpenuhi setelah pengecekan ulang.");
    }
}

// --- kondisi awal close BUY 03
if (  JumlahOrder(ORDER_TYPE_BUY) == 3 && 
      JumlahProfitBuyBerjalan > 10 && 
      bid >= targetHargaBuy05)
{
    Sleep(5000);  // jeda 5 detik

    int percobaan = 0;

    while (JumlahOrder(ORDER_TYPE_BUY) == 3 && 
           JumlahProfitBuyBerjalan > 10 && 
           bid >= targetHargaBuy05 && 
           percobaan < 3)
    {
        percobaan++;

        // MT5: trade allowed check
        if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
        {
            TutupOrderDenganPengecekan(ORDER_TYPE_BUY, 100, "");
            break;

            Print(
                "Cek kondisi awal close BUY 03: JumlahOrder(BUY)=" , JumlahOrder(ORDER_TYPE_BUY),
                ", ProfitBuyBerjalan=" , JumlahProfitBuyBerjalan,
                ", Bid=" , bid,
                ", (hargaSellAkhir - RangeHariLalu) = " , targetHargaBuy03
            );
        }
    }

    if (percobaan >= 3)
    {
        TampilkanPeringatan("order", "Kondisi tidak terpenuhi setelah pengecekan ulang.");
    }
}

// --- kondisi awal close BUY 04
if (  JumlahOrder(ORDER_TYPE_BUY) == 4 && 
      JumlahProfitBuyBerjalan > 10 && 
      bid >= targetHargaBuy05)
{
    Sleep(5000);  // jeda 5 detik

    int percobaan = 0;

    while (JumlahOrder(ORDER_TYPE_BUY) == 4 && 
           JumlahProfitBuyBerjalan > 10 && 
           bid >= targetHargaBuy05 && 
           percobaan < 3)
    {
        percobaan++;

        // MT5: trade allowed check
        if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
        {
            TutupOrderDenganPengecekan(ORDER_TYPE_BUY, 100, "");
            break;

            Print(
                "Cek kondisi awal close BUY 04: JumlahOrder(BUY)=" , JumlahOrder(ORDER_TYPE_BUY),
                ", ProfitBuyBerjalan=" , JumlahProfitBuyBerjalan,
                ", Bid=" , bid,
                ", (hargaBuyAkhir + faktorTP_185) = " , targetHargaBuy04
            );
        }
    }

    if (percobaan >= 3)
    {
        TampilkanPeringatan("order", "Kondisi tidak terpenuhi setelah pengecekan ulang.");
    }
}

// --- kondisi awal close BUY 05
if (  JumlahOrder(ORDER_TYPE_BUY) >= 5 && 
      JumlahProfitBuyBerjalan > 10 && 
      bid >= targetHargaBuy05)
{
    Sleep(5000);  // jeda 5 detik

    int percobaan = 0;

    while (JumlahOrder(ORDER_TYPE_BUY) >= 4 && 
           JumlahProfitBuyBerjalan > 10 && 
           bid >= targetHargaBuy05 && 
           percobaan < 3)
    {
        percobaan++;

        // MT5: trade allowed check
        if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
        {
            TutupOrderDenganPengecekan(ORDER_TYPE_BUY, 100, "");
            break;

            Print(
                "Cek kondisi awal close BUY 04: JumlahOrder(BUY)=" , JumlahOrder(ORDER_TYPE_BUY),
                ", ProfitBuyBerjalan=" , JumlahProfitBuyBerjalan,
                ", Bid=" , bid,
                ", (hargaBuyAkhir + faktorTP_09) = " , targetHargaBuy05
            );
        }
    }

    if (percobaan >= 3)
    {
        TampilkanPeringatan("order", "Kondisi tidak terpenuhi setelah pengecekan ulang.");
    }
}
//+------------------------------------------------------------------+
//| KONDISI MENUTUP ORDER SELL (MT5 VERSION)                         |
//+------------------------------------------------------------------+

double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

// --- kondisi awal close SELL 01
if (  JumlahOrder(ORDER_TYPE_SELL) == 1 && 
      JumlahProfitSellBerjalan > 10 && 
      ask <= targetHargaSell04)
{
    Sleep(5000);

    int percobaan = 0;

    while (JumlahOrder(ORDER_TYPE_SELL) == 1 && 
           JumlahProfitSellBerjalan > 10 && 
           ask <= targetHargaSell04 && 
           percobaan < 3)
    {
        percobaan++;

        if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
        {
            TutupOrderDenganPengecekan(ORDER_TYPE_SELL, 100, "");
            break;

            Print(
                "Cek kondisi awal close SELL 01: JumlahOrder(SELL)=" , JumlahOrder(ORDER_TYPE_SELL),
                ", ProfitSellBerjalan=" , JumlahProfitSellBerjalan,
                ", Ask=" , ask,
                ", targetHargaSell01=" , targetHargaSell01
            );
        }
    }

    if (percobaan >= 3)
        TampilkanPeringatan("order", "Kondisi SELL 01 tidak terpenuhi setelah pengecekan ulang.");
}

// --- kondisi awal close SELL 02
if (  JumlahOrder(ORDER_TYPE_SELL) == 2 && 
      JumlahProfitSellBerjalan > 10 && 
      ask <= targetHargaSell04)
{
    Sleep(5000);

    int percobaan = 0;

    while (JumlahOrder(ORDER_TYPE_SELL) == 2 && 
           JumlahProfitSellBerjalan > 10 && 
           ask <= targetHargaSell04 && 
           percobaan < 3)
    {
        percobaan++;

        if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
        {
            TutupOrderDenganPengecekan(ORDER_TYPE_SELL, 100, "");
            break;

            Print(
                "Cek kondisi awal close SELL 02: JumlahOrder(SELL)=" , JumlahOrder(ORDER_TYPE_SELL),
                ", ProfitSellBerjalan=" , JumlahProfitSellBerjalan,
                ", Ask=" , ask,
                ", targetHargaSell02=" , targetHargaSell02
            );
        }
    }

    if (percobaan >= 3)
        TampilkanPeringatan("order", "Kondisi SELL 02 tidak terpenuhi setelah pengecekan ulang.");
}

// --- kondisi awal close SELL 03
if (  JumlahOrder(ORDER_TYPE_SELL) == 3 && 
      JumlahProfitSellBerjalan > 10 && 
      ask <= targetHargaSell05)
{
    Sleep(5000);

    int percobaan = 0;

    while (JumlahOrder(ORDER_TYPE_SELL) == 3 && 
           JumlahProfitSellBerjalan > 10 && 
           ask <= targetHargaSell05 && 
           percobaan < 3)
    {
        percobaan++;

        if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
        {
            TutupOrderDenganPengecekan(ORDER_TYPE_SELL, 100, "");
            break;

            Print(
                "Cek kondisi awal close SELL 03: JumlahOrder(SELL)=" , JumlahOrder(ORDER_TYPE_SELL),
                ", ProfitSellBerjalan=" , JumlahProfitSellBerjalan,
                ", Ask=" , ask,
                ", targetHargaSell03=" , targetHargaSell03
            );
        }
    }

    if (percobaan >= 3)
        TampilkanPeringatan("order", "Kondisi SELL 03 tidak terpenuhi setelah pengecekan ulang.");
}

// --- kondisi awal close SELL 04
if (  JumlahOrder(ORDER_TYPE_SELL) == 4 && 
      JumlahProfitSellBerjalan > 10 && 
      ask <= targetHargaSell05)
{
    Sleep(5000);

    int percobaan = 0;

    while (JumlahOrder(ORDER_TYPE_SELL) == 4 && 
           JumlahProfitSellBerjalan > 10 && 
           ask <= targetHargaSell05 && 
           percobaan < 3)
    {
        percobaan++;

        if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
        {
            TutupOrderDenganPengecekan(ORDER_TYPE_SELL, 100, "");
            break;

            Print(
                "Cek kondisi awal close SELL 04: JumlahOrder(SELL)=" , JumlahOrder(ORDER_TYPE_SELL),
                ", ProfitSellBerjalan=" , JumlahProfitSellBerjalan,
                ", Ask=" , ask,
                ", targetHargaSell04=" , targetHargaSell04
            );
        }
    }

    if (percobaan >= 3)
        TampilkanPeringatan("order", "Kondisi SELL 04 tidak terpenuhi setelah pengecekan ulang.");
}

// --- kondisi awal close SELL 05
if (  JumlahOrder(ORDER_TYPE_SELL) >= 5 && 
      JumlahProfitSellBerjalan > 10 && 
      ask <= targetHargaSell05)
{
    Sleep(5000);

    int percobaan = 0;

    while (JumlahOrder(ORDER_TYPE_SELL) >= 5 && 
           JumlahProfitSellBerjalan > 10 && 
           ask <= targetHargaSell05 && 
           percobaan < 3)
    {
        percobaan++;

        if (TerminalInfoInteger(TERMINAL_TRADE_ALLOWED))
        {
            TutupOrderDenganPengecekan(ORDER_TYPE_SELL, 100, "");
            break;

            Print(
                "Cek kondisi awal close SELL 05: JumlahOrder(SELL)=" , JumlahOrder(ORDER_TYPE_SELL),
                ", ProfitSellBerjalan=" , JumlahProfitSellBerjalan,
                ", Ask=" , ask,
                ", targetHargaSell05=" , targetHargaSell05
            );
        }
    }

    if (percobaan >= 3)
        TampilkanPeringatan("order", "Kondisi SELL 05 tidak terpenuhi setelah pengecekan ulang.");
}

// --- BUKA POSISI BUY (protected) ---

// --- BUKA POSISI BUY (SUPER PROTECTED) --- 
if (jumlahBuyMaster >= LevelTrigerMaster && profitBuyMaster <= 0 && 
    !HentikanTrading && BukaPosisiBuy)
{
    // CEK REAL-TIME POSISI (tidak pakai cache)
    int posisiBuySekarang = 0;
    for(int i = PositionsTotal()-1; i >= 0; i--)
    {
        if(PositionGetSymbol(i) == _Symbol && 
           PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
        {
            posisiBuySekarang++;
        }
    }
    
    if(posisiBuySekarang > 0) return; // ❌ SUDAH ADA POSISI BUY!
    
    // Proteksi flags
    static datetime lastBuyAttempt = 0;
    if(TimeCurrent() - lastBuyAttempt < 2) return; // Minimal 2 detik antar percobaan
    
    // Global same-tick protection
    if(TimeCurrent() == lastTickProcessed) return;
    if(TimeCurrent() - lastTradeTimeBuy < tradeCooldownSec) return;
    
    // Proteksi posisi terbuka
    if(!izinkanHedging && PositionsTotal() > 0) return;
    
    // SET FLAG & RECORD TIME
    lastBuyAttempt = TimeCurrent();
    lastTickProcessed = TimeCurrent();
    lastTradeTimeBuy = TimeCurrent();
    
    tiket = -1;
    bool orderTerbuka = false;
    int maxAttempt = 1; // ⚠️ HANYA 1 PERCOBAAN!
    
    for(int percobaan = 0; percobaan < maxAttempt && !orderTerbuka; percobaan++)
    {
        // REAL-TIME CHECK LAGI
        if(PositionsTotal() >= MaksimalOrder) break;
        
        double Harga = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
        double takeProfit = RangeBulanLalu;
        
        if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && 
           MQLInfoInteger(MQL_TRADE_ALLOWED))
        {
            tiket = KirimOrder(
                OP_BUY,
                Harga,
                LotAwal,
                "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_BUY), 2) +
                "/b" + Koment + "1#" + // PASTI 1 (karena cuma 1 order)
                NomorTelepon
            );
            
            if(tiket > 0)
            {
                orderTerbuka = true;
                ModifikasiOrderRelatif(tiket, 0, takeProfit);
                Print("✅ Order Buy dibuka: Ticket#", tiket);
                
                // VERIFIKASI: Tunggu sampai posisi benar-benar ada
                bool verified = false;
                for(int v = 0; v < 10 && !verified; v++)
                {
                    Sleep(100);
                    if(PositionSelectByTicket(tiket))
                    {
                        verified = true;
                        Print("✅ Order verified: Ticket#", tiket, " confirmed");
                    }
                }
                
                if(!verified)
                    Print("⚠️ Warning: Order ticket ", tiket, " not verified");
                
                // Screenshot dan notifikasi...
                AmbilScreenshot(tiket);
                
                // ... (notifikasi code tetap sama)
                
                break;
            }
        }
        
        if(percobaan < maxAttempt-1) Sleep(1000);
    }
    
    if(!orderTerbuka && tiket <= 0)
    {
        TampilkanPeringatan("error", "Gagal buka order BUY.");
    }
}
//-----end
//-----end


// --- BUKA POSISI BUY (Ke-2) ---
if (  SymbolInfoDouble(_Symbol, SYMBOL_ASK) <= HargaOrderTerakhir(ORDER_TYPE_BUY) - JarakMartingale * titikHarga &&
      JumlahOrder(ORDER_TYPE_BUY) >= 1 && !HentikanTrading  && !sedangBukaOrderBuy &&
      JumlahOrder(ORDER_TYPE_BUY) <= MaksimalOrder  &&  JumlahProfitBuyBerjalan < 0  
)
{
    // global same-tick protection
    if(TimeCurrent() == lastTickProcessed)
    {
        // sudah proses di tick ini, skip
    }
    else if(TimeCurrent() - lastTradeTimeBuy < tradeCooldownSec)
    {
        // belum lewat cooldown setelah trade terakhir
    }
    else
    {
        // proteksi posisi terbuka (kalau tidak mengizinkan hedging)
        if(!izinkanHedging && PositionsTotal() > 0)
        {
            // ada posisi lain — skip membuka
        }
        else
        {
            // set flags & timestamps
            sedangBukaOrderBuy = true;
            lastTickProcessed = TimeCurrent();
            lastTradeTimeBuy = TimeCurrent(); // block immediate re-open
            orderInProgressBuy  = true;

            tiket = -1;

            int percobaan = 0;
            while (percobaan < 3)
            {
                double Harga = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
                double takeProfit = RangeMingguLalu;

                // Cek trading MT5
                if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED))
                {
                    if (JumlahOrder(ORDER_TYPE_BUY) >= MaksimalOrder)
                        break;

                    // ============================
                    // Kirim ORDER BUY MT5
                    // ============================
                    tiket = KirimOrder(
                        OP_BUY,
                        Harga,
                        LotOrderTerakhir(ORDER_TYPE_BUY)*PengaliLot,
                        "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_BUY), 2) +
                        "/b" + Koment + DoubleToString(JumlahOrder(ORDER_TYPE_BUY) + 1, 0) + "#" +
                        NomorTelepon
                    );

                 if (tiket > 0)
                        {
                            ModifikasiOrderRelatif(tiket, 0, takeProfit);
                            Print("✅ Order Buy dibuka: Ticket#", tiket);
                        
                            // *** PANGGIL SCREENSHOT DI SINI ***
                            Print("DEBUG: Memanggil screenshot BUY...");
                            AmbilScreenshot(tiket);
                            // *** END ***
                           
                            // set lastTradeTimeBuy pada sukses open
                            lastTradeTimeBuy = TimeCurrent();
                        

                        // ============================
                        // Buat pesan notifikasi (sama seperti sebelumnya)
                        // ============================
                        string message = "Trade Notification\n";
                        message += "== " + _Symbol + " " + IntegerToString(tiket) + " \n";
                        message += "== " + __FILE__ + " " + NotifikasiKoment + " \n";
                        message += "====================\n";
                        message += "Name : " + AccountInfoString(ACCOUNT_NAME) + "\n";
                        message += "Pair : " + _Symbol + "\n";
                        message += "Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n";
                        message += "Ticket: #" + IntegerToString(tiket) + "\n";
                        message += "Type: Buy (Lots: " + DoubleToString(LotOrderTerakhir(ORDER_TYPE_BUY), 2) + 
                                   ") ke:" + IntegerToString(JumlahOrder(ORDER_TYPE_BUY)) + "\n";
                        message += "Entry: " + DoubleToString(HargaOrderTerakhir(ORDER_TYPE_BUY), 5) + "\n";
                        message += "TP: " + DoubleToString(HargaTakeProfitTerakhir(ORDER_TYPE_BUY), 5) + "\n";
                        message += "SL: " + DoubleToString(HargaStopLossTerakhir(ORDER_TYPE_BUY), 5) + "\n";

                        string filepath = NotifikasiKoment + "_" + python_telegramfiletxt;
                        int handle = FileOpen(filepath, FILE_WRITE | FILE_TXT);
                        if (handle != INVALID_HANDLE)
                        {
                            FileWrite(handle, message);
                            FileClose(handle);
                            Print("✅ Pesan disimpan, menunggu Python kirim ke Telegram");
                        }
                        else
                        {
                            Print("❌ Gagal menulis pesan ke file");
                        }

                        break;
                    } // if tiket>0
                } // if trade allowed

                percobaan++;
                if (percobaan < 3) Sleep(1000);
            } // while percobaan

            // Jika gagal setelah 3 kali
            if (tiket <= 0 &&
                TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
                MQLInfoInteger(MQL_TRADE_ALLOWED) &&
                (TimeCurrent() - TimeLocal() < 60))
            { 
                TampilkanPeringatan("error", "Gagal buka order BUY setelah 3x percobaan.");
                // beri sedikit jeda tambahan bila error
                lastTradeTimeBuy = TimeCurrent();
            }

            sedangBukaOrderBuy = false;
            orderInProgressBuy  = false;
        } // else boleh hedging / posisi kosong
    } // else cooldown ok
} // end buka buy

//-----end


// --- BUKA POSISI BUY (Ke-3) ---
if (  ask <= HargaOrderTerakhir(OP_BUY) - JarakMartingale * titikHarga &&
      JumlahOrder(ORDER_TYPE_BUY) == 2 && !HentikanTrading && !sedangBukaOrderBuy &&
      JumlahOrder(ORDER_TYPE_BUY) <= MaksimalOrder  &&  JumlahProfitBuyBerjalan < 0 
            )
{
    // global same-tick protection
    if(TimeCurrent() == lastTickProcessed)
    {
        // sudah proses di tick ini, skip
    }
    else if(TimeCurrent() - lastTradeTimeBuy < tradeCooldownSec)
    {
        // belum lewat cooldown setelah trade terakhir
    }
    else
    {
        // proteksi posisi terbuka (kalau tidak mengizinkan hedging)
        if(!izinkanHedging && PositionsTotal() > 0)
        {
            // ada posisi lain — skip membuka
        }
        else
        {
            // set flags & timestamps
            sedangBukaOrderBuy = true;
            lastTickProcessed = TimeCurrent();
            lastTradeTimeBuy = TimeCurrent(); // block immediate re-open
            orderInProgressBuy  = true;

            tiket = -1;

            int percobaan = 0;
            while (percobaan < 3)
            {
                double Harga = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
                double takeProfit = RangeHariLalu;

                // Cek trading MT5
                if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED))
                {
                    if (JumlahOrder(ORDER_TYPE_BUY) >= MaksimalOrder)
                        break;

                    // ============================
                    // Kirim ORDER BUY MT5
                    // ============================
                    tiket = KirimOrder(
                        OP_BUY,
                        Harga,
                        LotOrderTerakhir(ORDER_TYPE_BUY)*PengaliLot,
                        "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_BUY), 2) +
                        "/b" + Koment + DoubleToString(JumlahOrder(ORDER_TYPE_BUY) + 1, 0) + "#" +
                        NomorTelepon
                    );

                 if (tiket > 0)
                        {
                            ModifikasiOrderRelatif(tiket, 0, takeProfit);
                            Print("✅ Order Buy dibuka: Ticket#", tiket);
                        
                            // *** PANGGIL SCREENSHOT DI SINI ***
                            Print("DEBUG: Memanggil screenshot BUY...");
                            AmbilScreenshot(tiket);
                            // *** END ***
                           
                            // set lastTradeTimeBuy pada sukses open
                            lastTradeTimeBuy = TimeCurrent();
                        

                        // ============================
                        // Buat pesan notifikasi (sama seperti sebelumnya)
                        // ============================
                        string message = "Trade Notification\n";
                        message += "== " + _Symbol + " " + IntegerToString(tiket) + " \n";
                        message += "== " + __FILE__ + " " + NotifikasiKoment + " \n";
                        message += "====================\n";
                        message += "Name : " + AccountInfoString(ACCOUNT_NAME) + "\n";
                        message += "Pair : " + _Symbol + "\n";
                        message += "Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n";
                        message += "Ticket: #" + IntegerToString(tiket) + "\n";
                        message += "Type: Buy (Lots: " + DoubleToString(LotOrderTerakhir(ORDER_TYPE_BUY), 2) + 
                                   ") ke:" + IntegerToString(JumlahOrder(ORDER_TYPE_BUY)) + "\n";
                        message += "Entry: " + DoubleToString(HargaOrderTerakhir(ORDER_TYPE_BUY), 5) + "\n";
                        message += "TP: " + DoubleToString(HargaTakeProfitTerakhir(ORDER_TYPE_BUY), 5) + "\n";
                        message += "SL: " + DoubleToString(HargaStopLossTerakhir(ORDER_TYPE_BUY), 5) + "\n";

                        string filepath = NotifikasiKoment + "_" + python_telegramfiletxt;
                        int handle = FileOpen(filepath, FILE_WRITE | FILE_TXT);
                        if (handle != INVALID_HANDLE)
                        {
                            FileWrite(handle, message);
                            FileClose(handle);
                            Print("✅ Pesan disimpan, menunggu Python kirim ke Telegram");
                        }
                        else
                        {
                            Print("❌ Gagal menulis pesan ke file");
                        }

                        break;
                    } // if tiket>0
                } // if trade allowed

                percobaan++;
                if (percobaan < 3) Sleep(1000);
            } // while percobaan

            // Jika gagal setelah 3 kali
            if (tiket <= 0 &&
                TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
                MQLInfoInteger(MQL_TRADE_ALLOWED) &&
                (TimeCurrent() - TimeLocal() < 60))
            { 
                TampilkanPeringatan("error", "Gagal buka order BUY setelah 3x percobaan.");
                // beri sedikit jeda tambahan bila error
                lastTradeTimeBuy = TimeCurrent();
            }

            sedangBukaOrderBuy = false;
            orderInProgressBuy  = false;
        } // else boleh hedging / posisi kosong
    } // else cooldown ok
} // end buka buy

//-----end

// --- BUKA POSISI BUY (Ke-4) ---
if (  ask <= HargaOrderTerakhir(OP_BUY) - JarakMartingale * titikHarga &&
      JumlahOrder(ORDER_TYPE_BUY) == 3 && !HentikanTrading &&  !sedangBukaOrderBuy &&
      JumlahOrder(ORDER_TYPE_BUY) <= MaksimalOrder  &&  JumlahProfitBuyBerjalan < 0  
            )
{
    // global same-tick protection
    if(TimeCurrent() == lastTickProcessed)
    {
        // sudah proses di tick ini, skip
    }
    else if(TimeCurrent() - lastTradeTimeBuy < tradeCooldownSec)
    {
        // belum lewat cooldown setelah trade terakhir
    }
    else
    {
        // proteksi posisi terbuka (kalau tidak mengizinkan hedging)
        if(!izinkanHedging && PositionsTotal() > 0)
        {
            // ada posisi lain — skip membuka
        }
        else
        {
            // set flags & timestamps
            sedangBukaOrderBuy = true;
            lastTickProcessed = TimeCurrent();
            lastTradeTimeBuy = TimeCurrent(); // block immediate re-open
            orderInProgressBuy  = true;

            tiket = -1;

            int percobaan = 0;
            while (percobaan < 3)
            {
                double Harga = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
                double takeProfit = faktorTP_18;

                // Cek trading MT5
                if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED))
                {
                    if (JumlahOrder(ORDER_TYPE_BUY) >= MaksimalOrder)
                        break;

                    // ============================
                    // Kirim ORDER BUY MT5
                    // ============================
                    tiket = KirimOrder(
                        OP_BUY,
                        Harga,
                        LotOrderTerakhir(ORDER_TYPE_BUY)*PengaliLot,
                        "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_BUY), 2) +
                        "/b" + Koment + DoubleToString(JumlahOrder(ORDER_TYPE_BUY) + 1, 0) + "#" +
                        NomorTelepon
                    );

                 if (tiket > 0)
                        {
                            ModifikasiOrderRelatif(tiket, 0, takeProfit);
                            Print("✅ Order Buy dibuka: Ticket#", tiket);
                        
                            // *** PANGGIL SCREENSHOT DI SINI ***
                            Print("DEBUG: Memanggil screenshot BUY...");
                            AmbilScreenshot(tiket);
                            // *** END ***
                           
                            // set lastTradeTimeBuy pada sukses open
                            lastTradeTimeBuy = TimeCurrent();
                        

                        // ============================
                        // Buat pesan notifikasi (sama seperti sebelumnya)
                        // ============================
                        string message = "Trade Notification\n";
                        message += "== " + _Symbol + " " + IntegerToString(tiket) + " \n";
                        message += "== " + __FILE__ + " " + NotifikasiKoment + " \n";
                        message += "====================\n";
                        message += "Name : " + AccountInfoString(ACCOUNT_NAME) + "\n";
                        message += "Pair : " + _Symbol + "\n";
                        message += "Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n";
                        message += "Ticket: #" + IntegerToString(tiket) + "\n";
                        message += "Type: Buy (Lots: " + DoubleToString(LotOrderTerakhir(ORDER_TYPE_BUY), 2) + 
                                   ") ke:" + IntegerToString(JumlahOrder(ORDER_TYPE_BUY)) + "\n";
                        message += "Entry: " + DoubleToString(HargaOrderTerakhir(ORDER_TYPE_BUY), 5) + "\n";
                        message += "TP: " + DoubleToString(HargaTakeProfitTerakhir(ORDER_TYPE_BUY), 5) + "\n";
                        message += "SL: " + DoubleToString(HargaStopLossTerakhir(ORDER_TYPE_BUY), 5) + "\n";

                        string filepath = NotifikasiKoment + "_" + python_telegramfiletxt;
                        int handle = FileOpen(filepath, FILE_WRITE | FILE_TXT);
                        if (handle != INVALID_HANDLE)
                        {
                            FileWrite(handle, message);
                            FileClose(handle);
                            Print("✅ Pesan disimpan, menunggu Python kirim ke Telegram");
                        }
                        else
                        {
                            Print("❌ Gagal menulis pesan ke file");
                        }

                        break;
                    } // if tiket>0
                } // if trade allowed

                percobaan++;
                if (percobaan < 3) Sleep(1000);
            } // while percobaan

            // Jika gagal setelah 3 kali
            if (tiket <= 0 &&
                TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
                MQLInfoInteger(MQL_TRADE_ALLOWED) &&
                (TimeCurrent() - TimeLocal() < 60))
            { 
                TampilkanPeringatan("error", "Gagal buka order BUY setelah 3x percobaan.");
                // beri sedikit jeda tambahan bila error
                lastTradeTimeBuy = TimeCurrent();
            }

            sedangBukaOrderBuy = false;
            orderInProgressBuy  = false;
        } // else boleh hedging / posisi kosong
    } // else cooldown ok
} // end buka buy

//-----end


// --- BUKA POSISI BUY (Ke-5) ---
if (  ask <= HargaOrderTerakhir(OP_BUY) - JarakMartingale * titikHarga &&
      JumlahOrder(ORDER_TYPE_BUY) >= 4 && !HentikanTrading &&  !sedangBukaOrderBuy &&
      JumlahOrder(ORDER_TYPE_BUY) < MaksimalOrder  &&  JumlahProfitBuyBerjalan < 0  
      
      )
{
    // global same-tick protection
    if(TimeCurrent() == lastTickProcessed)
    {
        // sudah proses di tick ini, skip
    }
    else if(TimeCurrent() - lastTradeTimeBuy < tradeCooldownSec)
    {
        // belum lewat cooldown setelah trade terakhir
    }
    else
    {
        // proteksi posisi terbuka (kalau tidak mengizinkan hedging)
        if(!izinkanHedging && PositionsTotal() > 0)
        {
            // ada posisi lain — skip membuka
        }
        else
        {
            // set flags & timestamps
            sedangBukaOrderBuy = true;
            lastTickProcessed = TimeCurrent();
            lastTradeTimeBuy = TimeCurrent(); // block immediate re-open
            orderInProgressBuy  = true;

            tiket = -1;

            int percobaan = 0;
            while (percobaan < 3)
            {
                double Harga = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
                double takeProfit = faktorTP_09;

                // Cek trading MT5
                if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED))
                {
                    if (JumlahOrder(ORDER_TYPE_BUY) >= MaksimalOrder)
                        break;

                    // ============================
                    // Kirim ORDER BUY MT5
                    // ============================
                    tiket = KirimOrder(
                        OP_BUY,
                        Harga,
                        LotOrderTerakhir(ORDER_TYPE_BUY)*PengaliLot,
                        "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_BUY), 2) +
                        "/b" + Koment + DoubleToString(JumlahOrder(ORDER_TYPE_BUY) + 1, 0) + "#" +
                        NomorTelepon
                    );

                 if (tiket > 0)
                        {
                            ModifikasiOrderRelatif(tiket, 0, takeProfit);
                            Print("✅ Order Buy dibuka: Ticket#", tiket);
                        
                            // *** PANGGIL SCREENSHOT DI SINI ***
                            Print("DEBUG: Memanggil screenshot BUY...");
                            AmbilScreenshot(tiket);
                            // *** END ***
                           
                            // set lastTradeTimeBuy pada sukses open
                            lastTradeTimeBuy = TimeCurrent();
                        

                        // ============================
                        // Buat pesan notifikasi (sama seperti sebelumnya)
                        // ============================
                        string message = "Trade Notification\n";
                        message += "== " + _Symbol + " " + IntegerToString(tiket) + " \n";
                        message += "== " + __FILE__ + " " + NotifikasiKoment + " \n";
                        message += "====================\n";
                        message += "Name : " + AccountInfoString(ACCOUNT_NAME) + "\n";
                        message += "Pair : " + _Symbol + "\n";
                        message += "Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n";
                        message += "Ticket: #" + IntegerToString(tiket) + "\n";
                        message += "Type: Buy (Lots: " + DoubleToString(LotOrderTerakhir(ORDER_TYPE_BUY), 2) + 
                                   ") ke:" + IntegerToString(JumlahOrder(ORDER_TYPE_BUY)) + "\n";
                        message += "Entry: " + DoubleToString(HargaOrderTerakhir(ORDER_TYPE_BUY), 5) + "\n";
                        message += "TP: " + DoubleToString(HargaTakeProfitTerakhir(ORDER_TYPE_BUY), 5) + "\n";
                        message += "SL: " + DoubleToString(HargaStopLossTerakhir(ORDER_TYPE_BUY), 5) + "\n";

                        string filepath = NotifikasiKoment + "_" + python_telegramfiletxt;
                        int handle = FileOpen(filepath, FILE_WRITE | FILE_TXT);
                        if (handle != INVALID_HANDLE)
                        {
                            FileWrite(handle, message);
                            FileClose(handle);
                            Print("✅ Pesan disimpan, menunggu Python kirim ke Telegram");
                        }
                        else
                        {
                            Print("❌ Gagal menulis pesan ke file");
                        }

                        break;
                    } // if tiket>0
                } // if trade allowed

                percobaan++;
                if (percobaan < 3) Sleep(1000);
            } // while percobaan

            // Jika gagal setelah 3 kali
            if (tiket <= 0 &&
                TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
                MQLInfoInteger(MQL_TRADE_ALLOWED) &&
                (TimeCurrent() - TimeLocal() < 60))
            { 
                TampilkanPeringatan("error", "Gagal buka order BUY setelah 3x percobaan.");
                // beri sedikit jeda tambahan bila error
                lastTradeTimeBuy = TimeCurrent();
            }

            sedangBukaOrderBuy = false;
            orderInProgressBuy  = false;
        } // else boleh hedging / posisi kosong
    } // else cooldown ok
} // end buka buy

//-----end

// --- BUKA POSISI SELL (SUPER PROTECTED) --- 
if (jumlahSellMaster >= LevelTrigerMaster && profitSellMaster <= 0 && 
    !HentikanTrading && BukaPosisiSell)
{
    // 1. REAL-TIME POSITION CHECK (tidak pakai cache!)
    int posisiSellSekarang = 0;
    for(int i = PositionsTotal()-1; i >= 0; i--)
    {
        ulong ticket = PositionGetTicket(i);
        if(ticket > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol)
        {
            if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL)
                posisiSellSekarang++;
        }
    }
    
    if(posisiSellSekarang > 0) 
    {
        // Print("⚠️ Skip: Sudah ada ", posisiSellSekarang, " posisi SELL");
        return;
    }
    
    // 2. PROTECTION: Minimal 2 detik antar percobaan
    static datetime lastSellAttempt = 0;
    if(TimeCurrent() - lastSellAttempt < 2) return;
    
    // 3. Kondisi original (tapi tanpa JumlahOrder() yang bermasalah)
    if(sedangBukaOrderSell || orderInProgressSell) return;
    
    // 4. Global protections
    if(TimeCurrent() == lastTickProcessed) return;
    if(TimeCurrent() - lastTradeTimeSell < tradeCooldownSec) return;
    if(!izinkanHedging && PositionsTotal() > 0) return;
    
    // 5. SET FLAGS & TIMERS
    lastSellAttempt = TimeCurrent();
    lastTickProcessed = TimeCurrent();
    lastTradeTimeSell = TimeCurrent();
    sedangBukaOrderSell = true;
    orderInProgressSell = true;
    
    tiket = -1;
    bool orderTerbuka = false;
    int maxAttempt = 1; // ⚠️ HANYA 1 KALI COBA!
    
    for(int percobaan = 0; percobaan < maxAttempt && !orderTerbuka; percobaan++)
    {
        // REAL-TIME CHECK LAGI
        if(PositionsTotal() >= MaksimalOrder) break;
        
        double Harga = SymbolInfoDouble(_Symbol, SYMBOL_BID);
        double takeProfit = RangeBulanLalu;
        
        if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && 
           MQLInfoInteger(MQL_TRADE_ALLOWED))
        {
            tiket = KirimOrder(
                OP_SELL,
                Harga,
                LotAwal,
                "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_SELL), 2) +
                "/s" + Koment + "1#" + // PASTI "1" karena cuma 1 order
                NomorTelepon
            );
            
            if(tiket > 0)
            {
                orderTerbuka = true;
                ModifikasiOrderRelatif(tiket, 0, takeProfit);
                Print("✅ Order Sell dibuka: Ticket#", tiket);
                
                // VERIFIKASI: Tunggu sampai posisi benar-benar ada
                bool verified = false;
                for(int v = 0; v < 10 && !verified; v++) // Max 1 detik
                {
                    Sleep(100);
                    if(PositionSelectByTicket(tiket))
                    {
                        verified = true;
                        Print("✅ SELL Order verified: Ticket#", tiket);
                    }
                }
                
                if(!verified)
                    Print("⚠️ Warning: SELL order ", tiket, " not verified");
                
                // Screenshot
                AmbilScreenshot(tiket);
                
                // Notifikasi Telegram
                string message = "Trade Notification\n";
                message += "== " + _Symbol + " " + IntegerToString(tiket) + " \n";
                message += "== " + __FILE__ + " " + NotifikasiKoment + " \n";
                message += "====================\n";
                message += "Name : " + AccountInfoString(ACCOUNT_NAME) + "\n";
                message += "Pair : " + _Symbol + "\n";
                message += "Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n";
                message += "Ticket: #" + IntegerToString(tiket) + "\n";
                message += "Type: Sell (Lots: " + DoubleToString(LotAwal, 2) + ") ke:1\n";
                message += "Entry: " + DoubleToString(Harga, 5) + "\n";
                message += "TP: " + DoubleToString(Harga - takeProfit, 5) + "\n";
                message += "SL: " + DoubleToString(Harga + (takeProfit * 0.5), 5) + "\n"; // Contoh SL
                
                string filepath = NotifikasiKoment + "_" + python_telegramfiletxt;
                int handle = FileOpen(filepath, FILE_WRITE | FILE_TXT);
                if (handle != INVALID_HANDLE)
                {
                    FileWrite(handle, message);
                    FileClose(handle);
                    Print("✅ Pesan SELL disimpan untuk Telegram");
                }
                
                break;
            }
        }
        
        if(percobaan < maxAttempt-1) Sleep(1000);
    }
    
    // RESET FLAGS
    sedangBukaOrderSell = false;
    orderInProgressSell = false;
    
    if(!orderTerbuka && tiket <= 0)
    {
        TampilkanPeringatan("error", "Gagal buka order SELL.");
    }
}

// --- BUKA POSISI SELL (Ke -2 ) --- 
if (  SymbolInfoDouble(_Symbol, SYMBOL_BID) >= HargaOrderTerakhir(ORDER_TYPE_SELL) + JarakMartingale * titikHarga &&
      JumlahOrder(ORDER_TYPE_SELL) >= 1 && !HentikanTrading  && !sedangBukaOrderSell &&
      JumlahOrder(ORDER_TYPE_SELL) <= MaksimalOrder  &&  JumlahProfitSellBerjalan < 0   
       )



{
    // global same-tick protection
    if(TimeCurrent() == lastTickProcessed)
    {
        // sudah proses di tick ini, skip
    }
    else if(TimeCurrent() - lastTradeTimeSell < tradeCooldownSec)
    {
        // belum lewat cooldown setelah trade terakhir
    }
    else
    {
        // proteksi posisi terbuka (kalau tidak mengizinkan hedging)
        if(!izinkanHedging && PositionsTotal() > 0)
        {
            // ada posisi lain — skip membuka
        }
        else
        {
            // set flags & timestamps
            sedangBukaOrderSell = true;
            lastTickProcessed   = TimeCurrent();
            lastTradeTimeSell   = TimeCurrent(); // block immediate re-open
            orderInProgressSell = true;


            tiket = -1;
            int percobaan = 0;

            while (percobaan < 3)
            {
                double Harga      = SymbolInfoDouble(_Symbol, SYMBOL_BID);   // 🔻 SELL pakai BID
                double takeProfit = RangeMingguLalu;

                if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED))
                {
                    if (JumlahOrder(ORDER_TYPE_SELL) >= MaksimalOrder)
                        break;

                    // ============================
                    // Kirim ORDER SELL MT5
                    // ============================
                    tiket = KirimOrder(
                        OP_SELL,
                        Harga,
                        LotOrderTerakhir(ORDER_TYPE_SELL)*PengaliLot,
                        "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_SELL), 2) +
                        "/s" + Koment + DoubleToString(JumlahOrder(ORDER_TYPE_SELL) + 1, 0) + "#" +
                        NomorTelepon
                    );

                    if (tiket > 0)
                    {
                        ModifikasiOrderRelatif(tiket, 0, takeProfit);
                        Print("✅ Order Sell dibuka: Ticket#", tiket);

                        // *** SCREENSHOT ***
                        Print("DEBUG: Memanggil screenshot SELL...");
                        AmbilScreenshot(tiket);

                        lastTradeTimeSell = TimeCurrent();

                        // ============================
                        // Pesan notifikasi
                        // ============================
                        string message = "Trade Notification\n";
                        message += "== " + _Symbol + " " + IntegerToString(tiket) + " \n";
                        message += "== " + __FILE__ + " " + NotifikasiKoment + " \n";
                        message += "====================\n";
                        message += "Name : " + AccountInfoString(ACCOUNT_NAME) + "\n";
                        message += "Pair : " + _Symbol + "\n";
                        message += "Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n";
                        message += "Ticket: #" + IntegerToString(tiket) + "\n";
                        message += "Type: Sell (Lots: " + DoubleToString(LotOrderTerakhir(ORDER_TYPE_SELL), 2) +
                                   ") ke:" + IntegerToString(JumlahOrder(ORDER_TYPE_SELL)) + "\n";
                        message += "Entry: " + DoubleToString(HargaOrderTerakhir(ORDER_TYPE_SELL), 5) + "\n";
                        message += "TP: " + DoubleToString(HargaTakeProfitTerakhir(ORDER_TYPE_SELL), 5) + "\n";
                        message += "SL: " + DoubleToString(HargaStopLossTerakhir(ORDER_TYPE_SELL), 5) + "\n";

                        string filepath = NotifikasiKoment + "_" + python_telegramfiletxt;
                        int handle = FileOpen(filepath, FILE_WRITE | FILE_TXT);
                        if (handle != INVALID_HANDLE)
                        {
                            FileWrite(handle, message);
                            FileClose(handle);
                            Print("✅ Pesan disimpan, menunggu Python kirim ke Telegram");
                        }

                        break;
                    }
                }

                percobaan++;
                if (percobaan < 3) Sleep(1000);
            }

            if (tiket <= 0 &&
                TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
                MQLInfoInteger(MQL_TRADE_ALLOWED))
            {
                TampilkanPeringatan("error", "Gagal buka order SELL setelah 3x percobaan.");
                lastTradeTimeSell = TimeCurrent();
            }

            sedangBukaOrderSell = false;
            orderInProgressSell  = false;

        } // else boleh hedging / posisi kosong
    } // else cooldown ok
} // end buka buy


// --- BUKA POSISI SELL (Ke -3 ) --- 
if (  SymbolInfoDouble(_Symbol, SYMBOL_BID) >= HargaOrderTerakhir(OP_SELL) + JarakMartingale * titikHarga &&
      JumlahOrder(ORDER_TYPE_SELL) == 2 && !HentikanTrading  && !sedangBukaOrderSell &&
      JumlahOrder(ORDER_TYPE_SELL) <= MaksimalOrder  &&  JumlahProfitSellBerjalan < 0   
            )



{
    // global same-tick protection
    if(TimeCurrent() == lastTickProcessed)
    {
        // sudah proses di tick ini, skip
    }
    else if(TimeCurrent() - lastTradeTimeSell < tradeCooldownSec)
    {
        // belum lewat cooldown setelah trade terakhir
    }
    else
    {
        // proteksi posisi terbuka (kalau tidak mengizinkan hedging)
        if(!izinkanHedging && PositionsTotal() > 0)
        {
            // ada posisi lain — skip membuka
        }
        else
        {
            // set flags & timestamps
            sedangBukaOrderSell = true;
            lastTickProcessed   = TimeCurrent();
            lastTradeTimeSell   = TimeCurrent(); // block immediate re-open
            orderInProgressSell  = true;


            tiket = -1;
            int percobaan = 0;

            while (percobaan < 3)
            {
                double Harga      = SymbolInfoDouble(_Symbol, SYMBOL_BID);   // 🔻 SELL pakai BID
                double takeProfit = RangeHariLalu;

                if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED))
                {
                    if (JumlahOrder(ORDER_TYPE_SELL) >= MaksimalOrder)
                        break;

                    // ============================
                    // Kirim ORDER SELL MT5
                    // ============================
                    tiket = KirimOrder(
                        OP_SELL,
                        Harga,
                        LotOrderTerakhir(ORDER_TYPE_SELL)*PengaliLot,
                        "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_SELL), 2) +
                        "/s" + Koment + DoubleToString(JumlahOrder(ORDER_TYPE_SELL) + 1, 0) + "#" +
                        NomorTelepon
                    );

                    if (tiket > 0)
                    {
                        ModifikasiOrderRelatif(tiket, 0, takeProfit);
                        Print("✅ Order Sell dibuka: Ticket#", tiket);

                        // *** SCREENSHOT ***
                        Print("DEBUG: Memanggil screenshot SELL...");
                        AmbilScreenshot(tiket);

                        lastTradeTimeSell = TimeCurrent();

                        // ============================
                        // Pesan notifikasi
                        // ============================
                        string message = "Trade Notification\n";
                        message += "== " + _Symbol + " " + IntegerToString(tiket) + " \n";
                        message += "== " + __FILE__ + " " + NotifikasiKoment + " \n";
                        message += "====================\n";
                        message += "Name : " + AccountInfoString(ACCOUNT_NAME) + "\n";
                        message += "Pair : " + _Symbol + "\n";
                        message += "Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n";
                        message += "Ticket: #" + IntegerToString(tiket) + "\n";
                        message += "Type: Sell (Lots: " + DoubleToString(LotOrderTerakhir(ORDER_TYPE_SELL), 2) +
                                   ") ke:" + IntegerToString(JumlahOrder(ORDER_TYPE_SELL)) + "\n";
                        message += "Entry: " + DoubleToString(HargaOrderTerakhir(ORDER_TYPE_SELL), 5) + "\n";
                        message += "TP: " + DoubleToString(HargaTakeProfitTerakhir(ORDER_TYPE_SELL), 5) + "\n";
                        message += "SL: " + DoubleToString(HargaStopLossTerakhir(ORDER_TYPE_SELL), 5) + "\n";

                        string filepath = NotifikasiKoment + "_" + python_telegramfiletxt;
                        int handle = FileOpen(filepath, FILE_WRITE | FILE_TXT);
                        if (handle != INVALID_HANDLE)
                        {
                            FileWrite(handle, message);
                            FileClose(handle);
                            Print("✅ Pesan disimpan, menunggu Python kirim ke Telegram");
                        }

                        break;
                    }
                }

                percobaan++;
                if (percobaan < 3) Sleep(1000);
            }

            if (tiket <= 0 &&
                TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
                MQLInfoInteger(MQL_TRADE_ALLOWED))
            {
                TampilkanPeringatan("error", "Gagal buka order SELL setelah 3x percobaan.");
                lastTradeTimeSell = TimeCurrent();
            }

            sedangBukaOrderSell = false;
            orderInProgressSell = false;

        } // else boleh hedging / posisi kosong
    } // else cooldown ok
} // end buka sell

//-----end
// --- BUKA POSISI SELL (Ke -3 ) --- 
if (  SymbolInfoDouble(_Symbol, SYMBOL_BID) >= HargaOrderTerakhir(ORDER_TYPE_SELL) + JarakMartingale * titikHarga &&
      JumlahOrder(ORDER_TYPE_SELL) == 2 && !HentikanTrading  && !sedangBukaOrderSell &&
      JumlahOrder(ORDER_TYPE_SELL) <= MaksimalOrder  &&  JumlahProfitSellBerjalan < 0   
            
)



{
    // global same-tick protection
    if(TimeCurrent() == lastTickProcessed)
    {
        // sudah proses di tick ini, skip
    }
    else if(TimeCurrent() - lastTradeTimeSell < tradeCooldownSec)
    {
        // belum lewat cooldown setelah trade terakhir
    }
    else
    {
        // proteksi posisi terbuka (kalau tidak mengizinkan hedging)
        if(!izinkanHedging && PositionsTotal() > 0)
        {
            // ada posisi lain — skip membuka
        }
        else
        {
            // set flags & timestamps
            sedangBukaOrderSell = true;
            lastTickProcessed   = TimeCurrent();
            lastTradeTimeSell   = TimeCurrent(); // block immediate re-open
            orderInProgressSell  = true;


            tiket = -1;
            int percobaan = 0;

            while (percobaan < 3)
            {
                double Harga      = SymbolInfoDouble(_Symbol, SYMBOL_BID);   // 🔻 SELL pakai BID
                double takeProfit = RangeHariLalu;

                if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED))
                {
                    if (JumlahOrder(ORDER_TYPE_SELL) >= MaksimalOrder)
                        break;

                    // ============================
                    // Kirim ORDER SELL MT5
                    // ============================
                    tiket = KirimOrder(
                        OP_SELL,
                        Harga,
                        LotOrderTerakhir(ORDER_TYPE_SELL)*PengaliLot,
                        "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_SELL), 2) +
                        "/s" + Koment + DoubleToString(JumlahOrder(ORDER_TYPE_SELL) + 1, 0) + "#" +
                        NomorTelepon
                    );

                    if (tiket > 0)
                    {
                        ModifikasiOrderRelatif(tiket, 0, takeProfit);
                        Print("✅ Order Sell dibuka: Ticket#", tiket);

                        // *** SCREENSHOT ***
                        Print("DEBUG: Memanggil screenshot SELL...");
                        AmbilScreenshot(tiket);

                        lastTradeTimeSell = TimeCurrent();

                        // ============================
                        // Pesan notifikasi
                        // ============================
                        string message = "Trade Notification\n";
                        message += "== " + _Symbol + " " + IntegerToString(tiket) + " \n";
                        message += "== " + __FILE__ + " " + NotifikasiKoment + " \n";
                        message += "====================\n";
                        message += "Name : " + AccountInfoString(ACCOUNT_NAME) + "\n";
                        message += "Pair : " + _Symbol + "\n";
                        message += "Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n";
                        message += "Ticket: #" + IntegerToString(tiket) + "\n";
                        message += "Type: Sell (Lots: " + DoubleToString(LotOrderTerakhir(ORDER_TYPE_SELL), 2) +
                                   ") ke:" + IntegerToString(JumlahOrder(ORDER_TYPE_SELL)) + "\n";
                        message += "Entry: " + DoubleToString(HargaOrderTerakhir(ORDER_TYPE_SELL), 5) + "\n";
                        message += "TP: " + DoubleToString(HargaTakeProfitTerakhir(ORDER_TYPE_SELL), 5) + "\n";
                        message += "SL: " + DoubleToString(HargaStopLossTerakhir(ORDER_TYPE_SELL), 5) + "\n";

                        string filepath = NotifikasiKoment + "_" + python_telegramfiletxt;
                        int handle = FileOpen(filepath, FILE_WRITE | FILE_TXT);
                        if (handle != INVALID_HANDLE)
                        {
                            FileWrite(handle, message);
                            FileClose(handle);
                            Print("✅ Pesan disimpan, menunggu Python kirim ke Telegram");
                        }

                        break;
                    }
                }

                percobaan++;
                if (percobaan < 3) Sleep(1000);
            }

            if (tiket <= 0 &&
                TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
                MQLInfoInteger(MQL_TRADE_ALLOWED))
            {
                TampilkanPeringatan("error", "Gagal buka order SELL setelah 3x percobaan.");
                lastTradeTimeSell = TimeCurrent();
            }

            sedangBukaOrderSell = false;
            orderInProgressSell  = false;

        } // else boleh hedging / posisi kosong
    } // else cooldown ok
} // end buka sell

// --- BUKA POSISI SELL (Ke -4 ) --- 
if (  SymbolInfoDouble(_Symbol, SYMBOL_BID) >= HargaOrderTerakhir(ORDER_TYPE_SELL) + JarakMartingale * titikHarga &&
      JumlahOrder(ORDER_TYPE_SELL) == 4 && !HentikanTrading  && !sedangBukaOrderSell &&
      JumlahOrder(ORDER_TYPE_SELL) < MaksimalOrder  &&  JumlahProfitSellBerjalan < 0    
           )



{
    // global same-tick protection
    if(TimeCurrent() == lastTickProcessed)
    {
        // sudah proses di tick ini, skip
    }
    else if(TimeCurrent() - lastTradeTimeSell < tradeCooldownSec)
    {
        // belum lewat cooldown setelah trade terakhir
    }
    else
    {
        // proteksi posisi terbuka (kalau tidak mengizinkan hedging)
        if(!izinkanHedging && PositionsTotal() > 0)
        {
            // ada posisi lain — skip membuka
        }
        else
        {
            // set flags & timestamps
            sedangBukaOrderSell = true;
            lastTickProcessed   = TimeCurrent();
            lastTradeTimeSell   = TimeCurrent(); // block immediate re-open
            orderInProgressSell  = true;

            tiket = -1;
            int percobaan = 0;

            while (percobaan < 3)
            {
                double Harga      = SymbolInfoDouble(_Symbol, SYMBOL_BID);   // 🔻 SELL pakai BID
                double takeProfit = faktorTP_18;

                if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED))
                {
                    if (JumlahOrder(ORDER_TYPE_SELL) >= MaksimalOrder)
                        break;

                    // ============================
                    // Kirim ORDER SELL MT5
                    // ============================
                    tiket = KirimOrder(
                        OP_SELL,
                        Harga,
                        LotOrderTerakhir(ORDER_TYPE_SELL)*PengaliLot,
                        "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_SELL), 2) +
                        "/s" + Koment + DoubleToString(JumlahOrder(ORDER_TYPE_SELL) + 1, 0) + "#" +
                        NomorTelepon
                    );

                    if (tiket > 0)
                    {
                        ModifikasiOrderRelatif(tiket, 0, takeProfit);
                        Print("✅ Order Sell dibuka: Ticket#", tiket);

                        // *** SCREENSHOT ***
                        Print("DEBUG: Memanggil screenshot SELL...");
                        AmbilScreenshot(tiket);

                        lastTradeTimeSell = TimeCurrent();

                        // ============================
                        // Pesan notifikasi
                        // ============================
                        string message = "Trade Notification\n";
                        message += "== " + _Symbol + " " + IntegerToString(tiket) + " \n";
                        message += "== " + __FILE__ + " " + NotifikasiKoment + " \n";
                        message += "====================\n";
                        message += "Name : " + AccountInfoString(ACCOUNT_NAME) + "\n";
                        message += "Pair : " + _Symbol + "\n";
                        message += "Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n";
                        message += "Ticket: #" + IntegerToString(tiket) + "\n";
                        message += "Type: Sell (Lots: " + DoubleToString(LotOrderTerakhir(ORDER_TYPE_SELL), 2) +
                                   ") ke:" + IntegerToString(JumlahOrder(ORDER_TYPE_SELL)) + "\n";
                        message += "Entry: " + DoubleToString(HargaOrderTerakhir(ORDER_TYPE_SELL), 5) + "\n";
                        message += "TP: " + DoubleToString(HargaTakeProfitTerakhir(ORDER_TYPE_SELL), 5) + "\n";
                        message += "SL: " + DoubleToString(HargaStopLossTerakhir(ORDER_TYPE_SELL), 5) + "\n";

                        string filepath = NotifikasiKoment + "_" + python_telegramfiletxt;
                        int handle = FileOpen(filepath, FILE_WRITE | FILE_TXT);
                        if (handle != INVALID_HANDLE)
                        {
                            FileWrite(handle, message);
                            FileClose(handle);
                            Print("✅ Pesan disimpan, menunggu Python kirim ke Telegram");
                        }

                        break;
                    }
                }

                percobaan++;
                if (percobaan < 3) Sleep(1000);
            }

            if (tiket <= 0 &&
                TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
                MQLInfoInteger(MQL_TRADE_ALLOWED))
            {
                TampilkanPeringatan("error", "Gagal buka order SELL setelah 3x percobaan.");
                lastTradeTimeSell = TimeCurrent();
            }

            sedangBukaOrderSell = false;
            orderInProgressSell  = false;

        } // else boleh hedging / posisi kosong
    } // else cooldown ok
} // end buka sell

// --- BUKA POSISI SELL (Ke -5 ) --- 
if (  SymbolInfoDouble(_Symbol, SYMBOL_BID) >= HargaOrderTerakhir(ORDER_TYPE_SELL) + JarakMartingale * titikHarga &&
      JumlahOrder(ORDER_TYPE_SELL) >= 4 && !HentikanTrading  && !sedangBukaOrderSell &&
      JumlahOrder(ORDER_TYPE_SELL) <= MaksimalOrder  &&  JumlahProfitSellBerjalan < 0   
          )



{
    // global same-tick protection
    if(TimeCurrent() == lastTickProcessed)
    {
        // sudah proses di tick ini, skip
    }
    else if(TimeCurrent() - lastTradeTimeSell < tradeCooldownSec)
    {
        // belum lewat cooldown setelah trade terakhir
    }
    else
    {
        // proteksi posisi terbuka (kalau tidak mengizinkan hedging)
        if(!izinkanHedging && PositionsTotal() > 0)
        {
            // ada posisi lain — skip membuka
        }
        else
        {
            // set flags & timestamps
            sedangBukaOrderSell = true;
            lastTickProcessed   = TimeCurrent();
            lastTradeTimeSell   = TimeCurrent(); // block immediate re-open
            orderInProgressSell  = true;


            tiket = -1;
            int percobaan = 0;

            while (percobaan < 3)
            {
                double Harga      = SymbolInfoDouble(_Symbol, SYMBOL_BID);   // 🔻 SELL pakai BID
                double takeProfit = faktorTP_09;

                if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED))
                {
                    if (JumlahOrder(ORDER_TYPE_SELL) >= MaksimalOrder)
                        break;

                    // ============================
                    // Kirim ORDER SELL MT5
                    // ============================
                    tiket = KirimOrder(
                        OP_SELL,
                        Harga,
                        LotOrderTerakhir(ORDER_TYPE_SELL)*PengaliLot,
                        "$" + DoubleToString(HitungProfitBerjalan(ORDER_TYPE_SELL), 2) +
                        "/s" + Koment + DoubleToString(JumlahOrder(ORDER_TYPE_SELL) + 1, 0) + "#" +
                        NomorTelepon
                    );

                    if (tiket > 0)
                    {
                        ModifikasiOrderRelatif(tiket, 0, takeProfit);
                        Print("✅ Order Sell dibuka: Ticket#", tiket);

                        // *** SCREENSHOT ***
                        Print("DEBUG: Memanggil screenshot SELL...");
                        AmbilScreenshot(tiket);

                        lastTradeTimeSell = TimeCurrent();

                        // ============================
                        // Pesan notifikasi
                        // ============================
                        string message = "Trade Notification\n";
                        message += "== " + _Symbol + " " + IntegerToString(tiket) + " \n";
                        message += "== " + __FILE__ + " " + NotifikasiKoment + " \n";
                        message += "====================\n";
                        message += "Name : " + AccountInfoString(ACCOUNT_NAME) + "\n";
                        message += "Pair : " + _Symbol + "\n";
                        message += "Time: " + TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + "\n";
                        message += "Ticket: #" + IntegerToString(tiket) + "\n";
                        message += "Type: Sell (Lots: " + DoubleToString(LotOrderTerakhir(ORDER_TYPE_SELL), 2) +
                                   ") ke:" + IntegerToString(JumlahOrder(ORDER_TYPE_SELL)) + "\n";
                        message += "Entry: " + DoubleToString(HargaOrderTerakhir(ORDER_TYPE_SELL), 5) + "\n";
                        message += "TP: " + DoubleToString(HargaTakeProfitTerakhir(ORDER_TYPE_SELL), 5) + "\n";
                        message += "SL: " + DoubleToString(HargaStopLossTerakhir(ORDER_TYPE_SELL), 5) + "\n";

                        string filepath = NotifikasiKoment + "_" + python_telegramfiletxt;
                        int handle = FileOpen(filepath, FILE_WRITE | FILE_TXT);
                        if (handle != INVALID_HANDLE)
                        {
                            FileWrite(handle, message);
                            FileClose(handle);
                            Print("✅ Pesan disimpan, menunggu Python kirim ke Telegram");
                        }

                        break;
                    }
                }

                percobaan++;
                if (percobaan < 3) Sleep(1000);
            }

            if (tiket <= 0 &&
                TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
                MQLInfoInteger(MQL_TRADE_ALLOWED))
            {
                TampilkanPeringatan("error", "Gagal buka order SELL setelah 3x percobaan.");
                lastTradeTimeSell = TimeCurrent();
            }

            sedangBukaOrderSell = false;
            orderInProgressSell  = false;

        } // else boleh hedging / posisi kosong
    } // else cooldown ok
} // end buka sell


//-----end
}


//+------------------------------------------------------------------+
//| ONTIMER                                                          |
//+------------------------------------------------------------------+
void OnTimer()
{
    // Update dashboard--
   UpdateDashboard();
   //-------------------

    long tiket = -1;

    // --- Hitung profit ---
    double JumlahProfitBuyBerjalan =
        HitungProfitBerjalan(ORDER_TYPE_BUY) - (2 * HitungKomisiBerjalan(ORDER_TYPE_BUY));
    double JumlahProfitSellBerjalan =
        HitungProfitBerjalan(ORDER_TYPE_SELL) - (2 * HitungKomisiBerjalan(ORDER_TYPE_SELL));
    double JumlahProfitBuySellBerjalan =
        JumlahProfitBuyBerjalan + JumlahProfitSellBerjalan;

    // --- Weekly Levels ---
    double HighMingguLalu = iHigh(Symbol(), PERIOD_W1, 1);
    double LowMingguLalu  = iLow(Symbol(), PERIOD_W1, 1);
    double RangeMingguLalu= HighMingguLalu - LowMingguLalu;


    // --- Update Blink Color ---
    BlinkStep01 = (BlinkStep01 + 1) % ArraySize(BlinkColors01);
    BlinkStep02 = (BlinkStep02 + 1) % ArraySize(BlinkColors02);

    CurrentBlinkColor01 = BlinkColors01[BlinkStep01];
    CurrentBlinkColor02 = BlinkColors02[BlinkStep02];

    // --- Hitung jumlah order ---
    int JumlahOrderBuy  = HitungJumlahOrder(POSITION_TYPE_BUY);
    int JumlahOrderSell = HitungJumlahOrder(POSITION_TYPE_SELL);

    ENUM_BASE_CORNER LetakInfo = CORNER_RIGHT_UPPER;

    // ====================================================================
    //                      DISPLAY LABEL DASHBOARD
    // ====================================================================

    CreateObjectLabel("Label 01", "Century", 14,
        "== ETRADERCLUB == No." + IntegerToString((int)AccountInfoInteger(ACCOUNT_LOGIN)),
        LabelX, LabelY, clrRed, LetakInfo, RataBaris);

    CreateObjectLabel("Label 03", "Arial", 9,
        "Broker :  " + AccountInfoString(ACCOUNT_COMPANY),
        LabelX, LabelY + (LinePlus * 2), WarnaTeks, LetakInfo, RataBaris);

    CreateObjectLabel("Label 04", "Arial", 9,
        "Server :  " + AccountInfoString(ACCOUNT_SERVER),
        LabelX, LabelY + (LinePlus * 3), WarnaTeks, LetakInfo, RataBaris);

    CreateObjectLabel("Label 05", "Arial", 9,
        "Nama :  " + AccountInfoString(ACCOUNT_NAME),
        LabelX, LabelY + (LinePlus * 4), WarnaTeks, LetakInfo, RataBaris);

    CreateObjectLabel("Label 06", "Arial", 9,
        "Leverage : 1 : " +
        IntegerToString((int)AccountInfoInteger(ACCOUNT_LEVERAGE)) +
        "   Stop Level : " + IntegerToString(stopLevel),
        LabelX, LabelY + (LinePlus * 5), WarnaTeks, LetakInfo, RataBaris);

    // Profit info
    CreateObjectLabel("Label 08", "Arial", 9,
        "Profit :  $ " + DoubleToString(JumlahProfitBuySellBerjalan, 2),
        LabelX, LabelY + (LinePlus * 6) + 14, WarnaTeks, LetakInfo, RataBaris);

    CreateObjectLabel("Label 09", "Arial", 9,
        "Balance:  $ " + DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2),
        LabelX, LabelY + (LinePlus * 7) + 14, WarnaTeks, LetakInfo, RataBaris);

    // Order info
    CreateObjectLabel("Label 11", "Arial", 9,
        "Open Order Buy : " + IntegerToString(JumlahOrderBuy),
        LabelX, LabelY + (LinePlus * 8) + 20, clrTeal, LetakInfo, RataBaris);

    CreateObjectLabel("Label 12", "Arial", 9,
        "Open Buy : $ " + DoubleToString(JumlahProfitBuyBerjalan, 2),
        LabelX, LabelY + (LinePlus * 9) + 20, clrTeal, LetakInfo, RataBaris);

    CreateObjectLabel("Label 13", "Arial", 9,
        "Open Order Sell : " + IntegerToString(JumlahOrderSell),
        LabelX, LabelY + (LinePlus * 10) + 20, clrRed, LetakInfo, RataBaris);

    CreateObjectLabel("Label 14", "Arial", 9,
        "Open Sell : $ " + DoubleToString(JumlahProfitSellBerjalan, 2),
        LabelX, LabelY + (LinePlus * 11) + 20, clrRed, LetakInfo, RataBaris);

    // TIME INFO
    MqlDateTime currentTime, timeWIB;
    TimeCurrent(currentTime);

    datetime waktuWIB = TimeCurrent() + 5 * 3600;
    TimeToStruct(waktuWIB, timeWIB);

    string jamServer =  "Jam Server : " +
        StringFormat("%02d:%02d:%02d", currentTime.hour, currentTime.min, currentTime.sec);

    string jamWIB    = "/ WIB : " +
        StringFormat("%02d:%02d:%02d", timeWIB.hour, timeWIB.min, timeWIB.sec);

    CreateObjectLabel("Label 16", "Arial", 9,
        jamServer + " " + jamWIB,
        LabelX, LabelY + (LinePlus * 12) + 30,
        WarnaTeks, LetakInfo, RataBaris);

    // Blink Text
    CreateObjectLabel("Label 17", "Arial", 18,
        "---------------------------",
        LabelX, LabelY + (LinePlus * 12) + 40,
        CurrentBlinkColor02, LetakInfo, RataBaris);

    CreateObjectLabel("Label 18", "Comic Sans MS", 18,
        "Ajaibnya Sedekah",
        LabelX, LabelY + (LinePlus * 13) + 45,
        CurrentBlinkColor01, LetakInfo, RataBaris);

    CreateObjectLabel("Label 19", "Arial Bold", 18,
        "---------------------------",
        LabelX, LabelY + (LinePlus * 13) + 72,
        CurrentBlinkColor02, LetakInfo, RataBaris);
}

// --------------------------------------------------------------
// Fungsi Update Dashboard
// --------------------------------------------------------------
void UpdateDashboard()
{
   // Analisis simbol aktif
   SymbolStats stats = AnalyzeActiveSymbols();
   
   // Hitung level harga
   PriceLevels levels = CalculatePriceLevels(Symbol(), pairDigits);
   
   // Buat string dashboard
   string infoChart = CreateDashboardString(stats, levels, pairDigits);
   
   // Tampilkan di chart
   Comment(infoChart);
}
// --------------------------------------------------------------

