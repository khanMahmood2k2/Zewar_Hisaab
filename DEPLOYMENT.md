# Zewar Hisaab — Deployment Guide

## Why the "Server URL" icon appeared
The server icon (`Icons.dns_outlined`) on **Sign in** and **Account & Backup** is a **debug-only helper** for switching between local dev addresses (`127.0.0.1:8090`, `10.0.2.2:8090`, LAN IP).

In **release builds** (`flutter build appbundle --release` / `flutter build apk --release`):
- The Server URL icon is **automatically hidden** (`kDebugMode`).
- Saved debug URLs in `SharedPreferences` are **ignored**.
- Plain HTTP (`usesCleartextTraffic`) is **disabled** (enabled only in `android/app/src/debug/AndroidManifest.xml`).
- Users see a clean internet error message instead of `http://127.0.0.1:8090`.

---

## Step 1: Deploy PocketBase (Backend)
Deploy the included [Dockerfile](Dockerfile) to any host that supports persistent volumes & HTTPS (e.g. **Fly.io**, **Railway**, **Render**, or a **VPS** like Hetzner/DigitalOcean with Caddy/Nginx):

1. Mount a **persistent disk/volume** at `/pb/pb_data`.
2. Set the secret environment variable:
   - `GEMINI_API_KEY=<your-gemini-key>` *(do NOT commit or copy `.env` into the image)*
3. Wait for startup — PocketBase will automatically apply all migrations in `pb_migrations/` (`gold_rates`, `bills`, `gold_shops`, `shop_reviews`) and load all hooks in `pb_hooks/` (`chat.pb.js`, `bill_scan.pb.js`, `rates.pb.js`).
4. Open `https://your-pocketbase-domain/_/` and create your **superuser admin account**.
5. Keep `pb_hooks/data/pk_shops_202612.json` on the server alongside the hooks. Migration `1798321400_expand_pk_shops.js` imports its 788 listings. On a fresh server, the earlier OpenStreetMap seed in `tool/pakistan_shops_seed.json` is a separate import. See DOCUMENTATION.md for coverage and sources.
6. Verify live endpoints:
   - `GET https://your-pocketbase-domain/api/health`
   - `GET https://your-pocketbase-domain/api/rates/pakistan` (returns today's Sarafa Bazaar 24K rate and rolls over daily at **12:00 PM PKT / 07:00 UTC**)
   - `GET https://your-pocketbase-domain/api/collections/gold_shops/records`

---

## Step 2: Configure Android Release Identity & Monetization
1. **Unique Application ID:**
   - Replace `com.example.zewar_hisaab` in `android/app/build.gradle.kts` (`applicationId` and `namespace`) and `MainActivity.kt` package path with your own domain (e.g. `pk.zewarhisaab.app`) **before your first Play Store upload**.
2. **Release Signing Keystore:**
   ```bash
   keytool -genkey -v -keystore android/upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
   Create `android/key.properties` (already in `.gitignore`):
   ```properties
   storePassword=<password>
   keyPassword=<password>
   keyAlias=upload
   storeFile=../upload-keystore.jks
   ```
   `android/app/build.gradle.kts` automatically picks up `android/key.properties` for release signing.
3. **Production AdMob IDs:**
   - Replace the test App ID (`ca-app-pub-3940256099942544~3347511713`) in `android/app/src/main/AndroidManifest.xml` with your real AdMob App ID.
   - Pass your real banner unit ID at build time with `--dart-define=ADMOB_BANNER_ID=ca-app-pub-...`.
4. **Google Play Billing:**
   - In Google Play Console, create a one-time non-consumable in-app product with ID `zewar_remove_ads` (or pass `--dart-define=PRO_PRODUCT_ID=<your-id>`).
5. **Rotate your Gemini API key** before public launch if the current key was ever pasted into chat/logs, and set the new key only in your host's secret environment variable.

---

## Step 3: Build the Play Store App Bundle (`.aab`)
```bash
flutter build appbundle --release \
  --dart-define=PB_URL=https://api.yourdomain.com \
  --dart-define=ADMOB_BANNER_ID=ca-app-pub-xxxxxxxx/xxxxxxxxxx
```
Output: `build/app/outputs/bundle/release/app-release.aab` — upload this to Google Play Console (Internal testing track first).
