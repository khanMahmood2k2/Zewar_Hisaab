/// <reference path="../pb_data/types.d.ts" />
// Existing bills only have a summary. Never infer historical rates or charges.
migrate((app) => {
  const bills = app.findCollectionByNameOrId("bills");
  if (!bills.fields.getByName("calculation")) {
    bills.fields.add(new JSONField({ name: "calculation", maxSize: 4096 }));
    app.save(bills);
  }
}, () => {
  // Older clients ignore the optional field. Preserve the saved breakdowns.
});
