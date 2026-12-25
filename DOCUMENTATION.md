# Zewar Hisaab — Technical Documentation

This document describes the architecture, user flow, calculation formulas, backend collections, server-side endpoints, localization, monetization, and developer tooling for **Zewar Hisaab**.

---

## 1. Overview & Problem Solved

When buying gold jewellery in Pakistan, bills combine traditional weight units (**tola, masha, ratti**), gold purity (**24K, 22K, 21K, 18K**), daily Sarafa Bazaar rates, making charges (**banwai / mazdoori**), wastage (**kaat**), and stone charges. Calculating these by hand inside a shop is error-prone and makes comparing quotes across jewellers difficult.

**Zewar Hisaab** keeps all exact financial arithmetic deterministic and offline inside pure Dart (`lib/core/`), while using a lightweight **PocketBase** server for user accounts, cloud bill sync, daily 12:00 PM PKT Sarafa Bazaar rates, a community-reviewed gold shops map, an AI jewellery terms assistant, and multimodal receipt scanning.

---

## 2. System Architecture

```mermaid
flowchart LR
    App["Flutter Android App\n(Offline Bill Maths + UI)"]
    PB["PocketBase Server\n(Fly.io · SQLite + JS Hooks)"]
    Gemini["Google Gemini API\n(gemini-3.5-flash-lite)"]
    Sarafa["Pakistani Sarafa Benchmark\n(pakgold.net + Spot FX fallback)"]
    OSM["OpenStreetMap\n(Tiles + Overpass Import)"]
    Play["Google Play\n(AdMob + Play Billing)"]

    App <-->|"HTTPS REST / Auth"| PB
    App -->|"Map Tiles"| OSM
    App <-->|"Banner Ads & Pro IAP"| Play
    PB -->|"POST /api/chat & /api/bill/scan\n(GEMINI_API_KEY on server only)"| Gemini
    PB -->|"Daily 12:00 PM PKT Cron &\nGET /api/rates/pakistan"| Sarafa
```

### Security Principles
- **API keys never ship inside the app:** `GEMINI_API_KEY` lives strictly on the PocketBase server (environment secret on Fly.io or local `.env`).
- **Authenticated AI endpoints:** `/api/chat`, `/api/chat/report`, and `/api/bill/scan` require a valid PocketBase user token (`$apis.requireAuth()`).
- **Row-level privacy:** Bills in `bills` are strictly private to their owner (`owner = @request.auth.id`).
- **Release hardening:** Debug-only Server URL switching (`kDebugMode`) and cleartext HTTP (`android/app/src/debug/AndroidManifest.xml`) are stripped from release builds.

---

## 3. Application Flow & Screens

```mermaid
flowchart TD
    Splash["SplashScreen\n(Branded animation + service init)"]
    Splash -->|"Signed in"| Home["HomeScreen"]
    Splash -->|"Signed out"| Auth["AuthScreen\n(Sign In / Create Account / Guest)"]
    Auth -->|"Auth success or Continue offline"| Home
    Home --> Rates["RatesScreen\n(24K/22K/21K/18K + Silver)"]
    Home --> BillCheck["BillCheckScreen\n(Manual + Photo/PDF Scan)"]
    Home --> Compare["CompareScreen\n(Two Shops + Photo/PDF Scan)"]
    Home --> Shops["ShopsMapScreen\n(OpenStreetMap + 357+ Shops)"]
    Shops --> ShopDetail["ShopDetailScreen\n(Ratings & User Reviews)"]
    Home --> Chat["ChatScreen\n(AI Assistant + Report Dialog)"]
    Home --> Account["AccountBackupScreen\n(Profile, Sync & Saved Bills)"]
    Home --> Pro["ProScreen\n(Remove Ads via Play Billing)"]
    Account -->|"Sign out"| Auth
```

### Screen Summary
| Screen | File | Purpose |
|---|---|---|
| **Splash** | `lib/features/splash/splash_screen.dart` | Branded maroon/gold startup animation; initializes PocketBase auth restore, Billing, and Ads, then routes to `HomeScreen` or `AuthScreen`. |
| **Auth** | `lib/features/auth/auth_screen.dart` | Sign In and Create Account (requires **Full Name**, **Avatar photo**, **Email**, **Password ≥ 8 chars**), plus an offline guest option. |
| **Home** | `lib/features/home/home_screen.dart` | User greeting, live 24K/22K/21K/18K Sarafa rates hero card, Light/Dark theme toggle, `اردو` / `EN` toggle, navigation tiles, and `AdBanner`. |
| **Pakistan Gold Rates** | `lib/features/rates/rates_screen.dart` | Full daily table for 24K, 22K, 21K, 18K (per tola, 10 grams, 1 gram), Silver (Chandi), international XAU/USD & USD/PKR basis, and 12:00 PM PKT schedule. |
| **Check a Bill** | `lib/features/bill_check/bill_check_screen.dart` | Photo/PDF receipt scanner + manual calculator with auto-filled 24K rate, shop total gap check, local save, and automatic cloud backup when signed in. |
| **Compare Shops** | `lib/features/compare/compare_screen.dart` | Compares two shop quotes for the same piece weight & karat, with Photo/PDF scanning on both quote cards and a line-by-line savings table. |
| **Gold Shops Map** | `lib/features/shops/shops_map_screen.dart` | Interactive OpenStreetMap with search, 11 Pakistani city filter chips, zoom-aware markers, Map/List toggle, and pin-drop **Add shop** flow. |
| **Shop Details & Reviews** | `lib/features/shops/shop_detail_screen.dart` | Mini-map, shop contact info, aggregated star rating, interactive 1–5 star + written review form, and public community reviews list. |
| **Zewar Assistant** | `lib/features/chat/chat_screen.dart` | Multi-turn AI chat with starter chips, plain-text formatting, sign-in prompt when logged out, and a **Report** dialog on every AI response. |
| **Account & Backup** | `lib/features/account/account_backup_screen.dart` | Displays profile avatar/name/email, two-way **Backup & Sync**, saved bill history with cloud status icons, delete, and Sign Out confirmation. |
| **Pro (Remove Ads)** | `lib/features/pro/pro_screen.dart` | Google Play Billing screen for one-time `zewar_remove_ads` upgrade and purchase restoration. |

---

## 4. Core Calculation Formulas (`lib/core/`)

All bill arithmetic lives in pure Dart without Flutter dependencies so it is fast, deterministic, and unit-tested.

### Weight Conversions (`lib/core/units.dart`)
- $1\text{ tola} = 11.6638\text{ grams}$
- $1\text{ masha} = \frac{1}{12}\text{ tola} \approx 0.97198\text{ grams}$
- $1\text{ ratti} = \frac{1}{8}\text{ masha} = \frac{1}{96}\text{ tola} \approx 0.12150\text{ grams}$

### Purity & Bill Breakdown (`lib/core/bill_calculator.dart`)
Given weight in tola $W_{\text{tola}}$, purity fraction $P = \frac{\text{karat}}{24}$, and 24K rate per tola $R_{24}$:

- $\text{Gold Value} = W_{\text{tola}} \times R_{24} \times P$
- $\text{Making Charges} = \text{Gold Value} \times \frac{\text{making\%}}{100}$
- $\text{Wastage} = \text{Gold Value} \times \frac{\text{wastage\%}}{100}$
- $\text{Total} = \text{Gold Value} + \text{Making Charges} + \text{Wastage} + \text{Stones Cost}$
- $\text{Gap to Shop} = \text{Shop Total} - \text{Total}$
- $\text{Resale Estimate} = \text{Gold Value} \times \left(1 - \frac{\text{deduction\%}}{100}\right)$

### Daily Noon Rollover (`lib/core/gold_rates.dart`)
Pakistan Standard Time (PKT) is `UTC+5` year-round with no Daylight Saving Time, so **12:00 PM PKT (noon) = `07:00 UTC`**.
- `PakistanRates.lastNoonPktUtc(now)` computes the latest `07:00 UTC` boundary.
- `PakistanRates.nextNoonPktUtc(now)` computes the upcoming `07:00 UTC` boundary.

---

## 5. PocketBase Database Schema & Access Rules

Migrations in `pb_migrations/` automatically create and configure all collections:

| Collection | Key Fields | List / View Rule | Create Rule | Update / Delete Rule |
|---|---|---|---|---|
| `users` (auth) | `email`, `password`, `name`, `avatar` (file) | Owner / Auth default | Public registration | Owner only |
| `gold_rates` | `rate_24k` (number, required) | Public (`""`) | Admin / Server hook only | Admin only |
| `bills` | `owner` (→ `users`), `shop_name`, `weight_grams`, `karat`, `total`, `receipt` (file) | `owner = @request.auth.id` | `@request.auth.id != "" && @request.body.owner = @request.auth.id` | `owner = @request.auth.id` |
| `gold_shops` | `name`, `city`, `address`, `latitude`, `longitude`, `phone`, `added_by` (→ `users`) | Public (`""`) | `@request.auth.id != ""` | `added_by = @request.auth.id` |
| `shop_reviews` | `shop` (→ `gold_shops`, cascade delete), `reviewer` (→ `users`), `reviewer_name`, `rating` (1–5), `comment` | Public (`""`) | `@request.auth.id != "" && @request.body.reviewer = @request.auth.id` | `reviewer = @request.auth.id` |

---

## 6. Custom PocketBase Server Endpoints (`pb_hooks/`)

| Endpoint / Cron | File | Auth | Description |
|---|---|---|---|
| `GET /api/rates/pakistan` | `pb_hooks/rates.pb.js` | Public | Returns the locked daily 12:00 PM PKT Sarafa Bazaar 24K rate (primary source: `pakgold.net`, fallback: international spot XAU/USD × USD/PKR), plus silver & FX metadata and `next_update_at`. Lazily rolls over and saves a new `gold_rates` record if the server was offline at noon. Supports `?refresh=1` to force a fresh fetch. |
| `cronAdd("daily_pakistan_gold_rate", "0 7 * * *")` | `pb_hooks/rates.pb.js` | Server | Runs every day at `07:00 UTC` (`12:00 PM PKT`) to fetch and store the daily Sarafa 24K rate in `gold_rates`. |
| `POST /api/chat` | `pb_hooks/chat.pb.js` | Required | Accepts `{ question, history? }` (up to last 6 messages), calls Gemini `gemini-3.5-flash-lite` with Zewar Hisaab app & jewellery domain guardrails, and returns `{ answer }`. |
| `POST /api/chat/report` | `pb_hooks/chat.pb.js` | Required | Accepts `{ question, answer, reason, note }`, logs the report on the server, and persists to a `chat_reports` collection if present. |
| `POST /api/bill/scan` | `pb_hooks/bill_scan.pb.js` | Required | Accepts `{ fileBase64, mimeType }` (`image/jpeg`, `image/png`, `image/webp`, or `application/pdf`, max 6 MB raw), extracts structured bill fields via Gemini multimodal JSON mode (with 1 retry on transient `503`/`429`), and returns `{ ok, data }`. |

---

## 7. Localization, Theming & Branding

- **Localization (`lib/l10n/app_strings.dart`, `lib/services/locale_service.dart`):** Full English (`en`) and Urdu (`ur`) translations persisted in `SharedPreferences`. Switching to Urdu sets `MaterialApp.locale = Locale('ur')`, automatically enabling RTL layout across all widgets.
- **Theming (`lib/theme/app_colors.dart`, `lib/theme/app_theme.dart`, `lib/services/theme_service.dart`):** Material 3 Light (warm ivory surfaces) and Dark (deep plum-charcoal surfaces) themes built around bridal maroon (`#6D1A36`) and antique bullion gold (`#C9A227`).
- **Branding (`tool/generate_branding.py`):** Generates the app launcher icon (`icon.png`), Android adaptive foreground & monochrome icons, in-app `logo_mark.png`, and native pre-Flutter splash bitmap (`splash_logo.png`). Regenerate Android mipmaps via `dart run flutter_launcher_icons`.

---

## 8. Configuration & Build Flags (`--dart-define`)

| Variable | Default | Purpose |
|---|---|---|
| `PB_URL` | `http://127.0.0.1:8090` | PocketBase server base URL (pass `https://zewar-hisaab-api.fly.dev` for production builds). |
| `ADMOB_BANNER_ID` | Android/iOS Google test banner ID | Production AdMob banner ad unit ID. |
| `PRO_PRODUCT_ID` | `zewar_remove_ads` | Google Play Console non-consumable in-app product ID. |

---

## 9. Developer Tools & Testing

### Scripts in `tool/`
- **`tool/generate_branding.py`**: Rebuilds brand icon & splash PNG assets using Pillow.
- **`tool/import_osm_shops.py`**: Queries OpenStreetMap Overpass API across major Pakistani cities, deduplicates shops by name and proximity, saves `tool/pakistan_shops_seed.json`, and inserts new shops into `pb_data/data.db`. Supports `--dry-run` and `--from-json tool/pakistan_shops_seed.json`.

### Running Tests & Static Analysis
```bash
flutter analyze
flutter test
```
The test suite (`test/bill_calculator_test.dart` and `test/widget_test.dart`) covers unit conversions, bill breakdown & resale math, two-shop comparison, Pakistan bullion rate conversions, 12:00 PM PKT noon rollover boundaries, Splash → Auth routing, Urdu/RTL switching, Light/Dark theme toggling, Auth validation (name + avatar), `GoldShop`/`ShopReview` serialization, and `ScannedBillData` gram conversion & making-% derivation.
