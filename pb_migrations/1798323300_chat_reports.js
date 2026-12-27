/// <reference path="../pb_data/types.d.ts" />
migrate((app) => {
  // Retain any existing administrator-managed collection.
  let existing;
  try { existing = app.findCollectionByNameOrId("chat_reports") }
  catch (_) {}
  if (existing) return
  // All public API rules remain locked. Only the authenticated hook writes.
  app.save(new Collection({
    name: "chat_reports",
    type: "base",
    fields: [
      { name: "reporter", type: "relation", collectionId: app.findCollectionByNameOrId("users").id, maxSelect: 1, required: true, cascadeDelete: true },
      { name: "question", type: "text", max: 500 },
      { name: "answer", type: "text", max: 2000, required: true },
      { name: "reason", type: "text", max: 120 },
      { name: "note", type: "text", max: 500 },
      { name: "created", type: "autodate", onCreate: true },
    ],
  }))
}, () => {
  // Preserve reports on rollback.
})
