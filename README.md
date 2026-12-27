# Zewar Hisaab (زیور حساب)

**Check your jewellery bill before you pay.**

Zewar Hisaab is a Flutter Android application built for Pakistani gold jewellery buyers. It breaks down jewellery bills line by line using traditional Pakistani weight units (**tola, masha, ratti**) and purity (**24K, 22K, 21K, 18K**), compares quotes across shops, scans receipt photos and PDFs, tracks daily Pakistani Sarafa Bazaar gold rates, maps gold shops with community reviews, and includes an AI assistant for jewellery bill terminology.

> Full technical architecture, API reference, formulas, and database schema: see **[DOCUMENTATION.md](DOCUMENTATION.md)**.  
> Hosting & Play Store release instructions: see **[DEPLOYMENT.md](DEPLOYMENT.md)**.

---

## Key Features

- **Bill Checker:** Enter weight (`tola / masha / ratti`), karat (`24K / 22K / 21K / 18K`), 24K rate per tola, making charges (percentage or flat rupee fee), wastage (`%`), stones cost, and the shop's printed total to see an exact breakdown and any overcharge difference. Works completely offline.
- **Photo & PDF Bill/Quote Scanner:** Upload a camera photo, gallery image, or PDF receipt in **Check a bill** or **Compare shops** to auto-fill values via server-side Gemini extraction while Dart performs the calculations.
- **Compare Shops:** Compare quotes from two jewellers side by side for the same jewellery piece to see which quote is cheaper and by how much.
- **Daily Pakistan Sarafa Bazaar Rates:** Live daily **24K, 22K, 21K, 18K** gold (per tola, 10 grams, and 1 gram) and **Silver (Chandi)** rates that automatically roll over every day at **12:00 PM PKT (noon)** with offline caching.
- **Gold Shops Map & Community Reviews:** Google-Maps-style interactive experience (`flutter_map`, no paid Maps API key required) with **1,145 jewellery shop and bazaar listings across 144 Pakistani cities and towns (December 2026 snapshot)**, 5 map layers (Streets, Modern, Detailed OSM, Satellite, Dark), live GPS blue-dot accuracy halo with a **directional heading arrow puck** (live GPS heading with route-bearing fallback and forward cone), Web-Mercator marker clustering, in-app OSRM road route polylines & Drive/Bike/Walk ETA, **custom starting location directions** (choose GPS, search Pakistan places or gold shops, or use the **"Choose on map"** crosshair picker with a green origin pin and editable `<Start> → <Destination>` banner), 1-tap external Google Maps navigation & phone calling, Nominatim Pakistan place autocomplete, live **"Search this area"** Overpass discovery, precision crosshair pin-picker with reverse geocoding, and shared star ratings & breakdown histograms.
- **Find and save jewellers:** Tap **City** to search towns and see listing counts. Search across name, area and city together. Tap the bookmark on a shop card or list row to save it on this device, including shops discovered through OpenStreetMap. Use **Saved** to revisit them. **Distance** draws a fixed 1–25 km search circle around your GPS position or the map center if GPS is unavailable. Choose the distance again to recenter it.
- **Zewar AI Assistant:** Explains Pakistani jewellery terms (`banwai`, `wastage`, `kaat`, `tola`, `karat`) and app usage in English, Urdu, or Roman Urdu, with multi-turn context and a **Report** button on every AI response.
- **Account & Cloud Backup:** Open **Account & Backup → Edit profile** to change your name, photo or password. Tap a saved bill to review it, then **Edit bill → Check bill → Save changes** to update the same record. Use **Compare shops** on a receipt to prefill the first quote. Older records retain their original summary until you enter a full breakdown.
- **Offline bills:** New bills work offline. Use the import button in your account to move guest bills into that account. Signed-in edits that could not upload are kept on the phone for **Backup & Sync**.
- **English & Urdu (RTL) + Light & Dark Themes:** Instant language toggle (`اردو` / `EN`) with automatic RTL layout, plus bridal maroon & antique gold Material 3 Light and Dark themes.
- **Monetization Ready:** Google Mobile Ads banner integration + Google Play Billing one-time **Remove Ads (Pro)** non-consumable purchase and restore flow.

---

## Map data

The December 2026 expansion includes 757 listings from [Overture Maps Places](https://docs.overturemaps.org/guides/places/) and 31 from [OpenStreetMap contributors](https://www.openstreetmap.org/copyright). Tap the map attribution to see the sources and license. Locations and phone numbers come from public data and may be outdated. Confirm the shop before travelling.

## Tech Stack

| Layer | Technology |
|---|---|
| Mobile App | Flutter (Dart), Material 3 (`material_ui`) |
| Backend & Auth | PocketBase (`v0.40+` / `v0.43`), SQLite, JS Hooks (`pb_hooks/`) |
| Cloud Hosting | Fly.io (`Dockerfile` + `fly.toml`, Singapore `sin` region, persistent volume) |
| AI (Server-side) | Gemini API (`gemini-3.5-flash-lite`) via PocketBase hooks (key never ships in APK) |
| Maps | OpenStreetMap via `flutter_map` & `latlong2` + Overpass OSM shop importer |
| Monetization | `google_mobile_ads` & `in_app_purchase` |

---

## Quick Start (Local Development)

### Prerequisites
- Flutter SDK (`>= 3.3.0`) & Android SDK
- PocketBase (`brew install pocketbase` on macOS, or download from [pocketbase.io](https://pocketbase.io))

### 1. Start the PocketBase backend
Create a `.env` file in the project root (ignored by git):
```env
GEMINI_API_KEY=your_gemini_api_key
```
Start PocketBase:
```bash
pocketbase serve
```
PocketBase automatically applies all schemas in `pb_migrations/` and loads hooks from `pb_hooks/`.

### 2. Run the Flutter app
```bash
flutter pub get
flutter test
```

- **Physical Android phone via ADB (USB or Wireless):**
  ```bash
  adb reverse tcp:8090 tcp:8090
  flutter run
  ```
- **Android Emulator:**
  ```bash
  flutter run --dart-define=PB_URL=http://10.0.2.2:8090
  ```
- **Production / Fly.io backend:**
  ```bash
  flutter run --dart-define=PB_URL=https://zewar-hisaab-api.fly.dev
  ```

---

## Building a Release APK / App Bundle

```bash
flutter build apk --release \
  --dart-define=PB_URL=https://zewar-hisaab-api.fly.dev
```

Release builds automatically hide the debug Server URL picker, enforce HTTPS-only traffic, apply R8 shrinking with `android/app/proguard-rules.pro`, and sign using `android/key.properties` when present.

See **[DEPLOYMENT.md](DEPLOYMENT.md)** for full Fly.io deployment, Play Store keystore, AdMob, and Play Billing setup.

---

## Repository Layout

```text
lib/
  core/         # Pure Dart units, bill calculator, and Pakistan bullion rate maths
  data/         # Local bill storage (SharedPreferences)
  features/     # splash, auth, home, rates, bill_check, compare, shops, chat, account, pro
  l10n/         # English & Urdu (RTL) strings
  models/       # SavedBill, GoldShop, ShopReview, ScannedBillData
  services/     # PocketBase, Chat, BillScan, Shop, Locale, Theme, Ads, Play Billing
  theme/        # AppColors & Material 3 light/dark AppTheme
  widgets/      # BrandLogo, AdBanner
pb_hooks/       # Server-side JS routes: chat, report, bill_scan, daily Sarafa rates & cron
pb_migrations/  # PocketBase collection migrations (gold_rates, bills, gold_shops, shop_reviews)
tool/           # generate_branding.py, import_osm_shops.py, pakistan_shops_seed.json
test/           # Unit & widget tests (37 tests)
```

---

## Documentation

- **[DOCUMENTATION.md](DOCUMENTATION.md)** — Detailed architecture, bill formulas, PocketBase collections & rules, custom API endpoints, and developer tools
- **[DEPLOYMENT.md](DEPLOYMENT.md)** — Production deployment for Fly.io / Docker and Google Play release checklist
- **[pocketbase_setup.md](pocketbase_setup.md)** — Manual PocketBase collection setup reference
