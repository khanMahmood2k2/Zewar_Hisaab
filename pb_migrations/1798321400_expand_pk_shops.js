/// <reference path="../pb_data/types.d.ts" />
// Append the December 2026 catalogue. Never replace user edits or change
// existing IDs (shop_reviews and saved shops both depend on them).
migrate((app) => {
  const data = JSON.parse(toString($os.readFile(__hooks + "/data/pk_shops_202612.json")));
  const collection = app.findCollectionByNameOrId("gold_shops");
  const known = {};
  const key = (name, lat, lng) =>
    name.trim().toLowerCase() + "|" + lat.toFixed(5) + "|" + lng.toFixed(5);
  for (const rec of app.findAllRecords("gold_shops")) {
    known[rec.id] = true;
    known[key(rec.getString("name"), rec.getFloat("latitude"), rec.getFloat("longitude"))] = true;
  }
  for (const shop of data.shops) {
    const place = key(shop.name, shop.latitude, shop.longitude);
    if (known[shop.id] || known[place]) continue;
    const rec = new Record(collection);
    rec.set("id", shop.id);
    for (const field of ["name", "address", "city", "phone", "latitude", "longitude"]) {
      rec.set(field, shop[field]);
    }
    app.save(rec);
    known[shop.id] = known[place] = true;
  }
}, () => {
  // Keep community reviews and bookmarks intact on rollback.
});
