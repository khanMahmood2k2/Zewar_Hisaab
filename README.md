# Zewar Hisaab (skeleton)

Flutter app that checks a jewellery bill line by line.

## First run
1. Install Flutter and open this folder in Android Studio or VS Code.
2. This zip has no `android/` folder. Generate it once, inside this folder:
   `flutter create . --project-name zewar_hisaab --platforms android`
   If it asks about overwriting, keep your files (it does not touch `lib/` or `pubspec.yaml` content you wrote).
3. `flutter pub get`
4. `flutter test` (checks the calculator against the slide example)
5. `flutter run`

The bill check and saved records work offline with no server. Chatbot and sign-in need PocketBase: see `pocketbase_setup.md`.

## Modules
- `lib/theme`: brand colour palette (`AppColors`) and Material 3 light/dark themes (`AppTheme`)
- `lib/core`: units, bill maths (`BillCalculator.check`, `resaleEstimate`, `compare`), and `PakistanRates`
- `lib/data`: local saved records (`shared_preferences`, with cloud sync support)
- `lib/l10n`: English and Urdu strings with RTL layout support
- `lib/services`: PocketBase (`gold_rates` + live Pakistan bullion rates, auth & `bills` sync), chatbot & answer reports, theme & locale persistence, Google Mobile Ads, Google Play Billing
- `lib/widgets`: shared widgets (`BrandLogo`, `AdBanner`)
- `lib/features`: screens (splash → auth gate → home, rates, bill check, compare, gold shops map & reviews, chat with report button, account & backup, Pro/remove ads)
- `assets/branding` & `tool/generate_branding.py`: launcher icon, adaptive/monochrome icons, and splash artwork
- `pb_hooks`: server-side chatbot endpoint (`/api/chat`), report endpoint (`/api/chat/report`), bill/quote scanner (`/api/bill/scan`), and live rates endpoint (`/api/rates/pakistan`)
- `pb_migrations`: PocketBase schemas (`gold_rates`, `bills`, `gold_shops`, `shop_reviews`)

## App flow
`SplashScreen` (animated maroon + gold logo while services load) → `HomeScreen` if already signed in, otherwise `AuthScreen` (Sign in / Create account with required name & avatar, or continue offline without an account). Signing out returns to `AuthScreen`.

## Release configuration notes
- **PocketBase URL**: pass `--dart-define=PB_URL=http://<your-ip>:8090` (defaults to `http://10.0.2.2:8090` for Android emulator).
- **AdMob**: currently configured with Google's official test App ID in `android/app/src/main/AndroidManifest.xml` and test Banner Ad Unit ID. Replace the manifest App ID and pass `--dart-define=ADMOB_BANNER_ID=<your-unit-id>` for production.
- **Play Billing**: uses one-time non-consumable product ID `zewar_remove_ads` (override with `--dart-define=PRO_PRODUCT_ID=...`). Create this product in Google Play Console before releasing.
