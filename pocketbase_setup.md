# PocketBase setup

1. Download PocketBase from pocketbase.io and run `./pocketbase serve` (Windows: `pocketbase.exe serve`).
2. Open http://127.0.0.1:8090/_/ and create the admin account.
3. Use the built-in `users` auth collection.
4. Create collection `gold_rates` (base): `rate_24k` (number, required).
   - List/View rule: empty (public). Create/Update/Delete: admin only (leave blank = admin only in the UI as "locked").
5. Create collection `bills` (base) with fields: `owner` (relation to users, required), `shop_name` (text), `weight_grams` (number), `karat` (number), `total` (number), `receipt` (file, optional).
   - List/View/Update/Delete rule: `owner = @request.auth.id`
   - Create rule: `@request.auth.id != "" && @request.body.owner = @request.auth.id`
6. Copy `pb_hooks/chat.pb.js` next to the executable and restart with `GEMINI_API_KEY` set.
7. Run the app with your PC address: `flutter run --dart-define=PB_URL=http://<your-pc-ip>:8090`
   (the emulator default http://10.0.2.2:8090 reaches your PC).
