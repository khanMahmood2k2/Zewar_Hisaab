/// <reference path="../pb_data/types.d.ts" />
// Chatbot endpoint: POST /api/chat  { "question": "..." }
// Put this file in the pb_hooks folder next to the PocketBase executable.
// Reads GEMINI_API_KEY from the environment or from a .env file in the working directory.

routerAdd("POST", "/api/chat", (e) => {
  const body = e.requestInfo().body
  const question = String(body.question || "").slice(0, 500).trim()
  if (!question) return e.json(400, { answer: "Please type a question." })

  let apiKey = $os.getenv("GEMINI_API_KEY")
  if (!apiKey) {
    try {
      const envText = toString($os.readFile(".env"))
      const match = envText.match(/^GEMINI_API_KEY\s*=\s*(.+)$/m)
      if (match) apiKey = match[1].trim().replace(/^["']|["']$/g, "")
    } catch (_) {}
  }
  if (!apiKey) {
    return e.json(500, { answer: "Server is missing GEMINI_API_KEY." })
  }

  const system =
    "You are the Zewar assistant inside the Zewar Hisaab mobile app for Pakistan. " +
    "You help users in two ways: " +
    "(1) Explain Pakistani gold jewellery bill terms simply (tola, masha, ratti, grams, 24K/22K/21K/18K karat, making charges / banwai / mazdoori, wastage, and kaat / resale deduction). " +
    "(2) Explain how to use the Zewar Hisaab app screens: " +
    "- Pakistan Gold Rates (home card): shows today's 24K, 22K, 21K, 18K gold and silver rates per tola, 10g, and 1g; tap the card for the full board or refresh for updates. " +
    "- Check a bill: scan a receipt photo or PDF to auto-fill, or enter shop name (optional), weight (tola/masha/ratti), karat, 24K rate per tola (auto-filled when available), making %, wastage %, stones cost, and optional shop bill total; tap Check bill to see the breakdown and difference, then Save record. " +
    "- Compare shops: scan a photo or PDF quote for each shop (or enter manually) for one piece's weight and karat to see which shop is cheaper and by how much. " +
    "- Gold Shops Map: browse gold shops and Sarafa Bazaars on an interactive map, filter by city or search, add new shops by tapping the map, read other users' ratings and reviews, and post your own rating and review. " +
    "- Ask Zewar assistant: chat about jewellery terms or app usage; tap Report on any answer to flag mistakes. " +
    "- Account & Backup: sign in or create an account (with name and avatar) to back up and sync saved bills, view/delete saved records, or sign out. " +
    "- Remove Ads (Pro): optional one-time Google Play purchase to remove banner ads, or restore purchases. " +
    "- Top bar on Home: toggle Light/Dark theme and switch between English and Urdu (RTL). " +
    "Rules: Keep answers short, clear, and conversational. " +
    "Match the user's language strictly: if the question is in English, reply in English; if in Urdu script, reply in Urdu script; if in Roman Urdu, reply in Roman Urdu. " +
    "Use plain text only (no Markdown like **bold**, *bullets*, or # headings; use simple dashes or numbered lines if listing steps). " +
    "Do NOT do arithmetic or calculate totals (point users to Check a bill or Compare shops for exact maths). " +
    "Do NOT give investment advice, price predictions, or religious/zakat rulings, and do NOT claim to test gold purity."

  const contents = []
  const rawHistory = Array.isArray(body.history) ? body.history.slice(-6) : []
  for (let i = 0; i < rawHistory.length; i++) {
    const item = rawHistory[i]
    if (!item || typeof item !== "object") continue
    const role = item.role === "model" ? "model" : "user"
    const text = String(item.text || "").slice(0, 800).trim()
    if (!text) continue
    contents.push({ role: role, parts: [{ text: text }] })
  }
  contents.push({ role: "user", parts: [{ text: question }] })

  const res = $http.send({
    url:
      "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=" +
      apiKey,
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({
      systemInstruction: { parts: [{ text: system }] },
      contents: contents,
    }),
    timeout: 20,
  })

  if (res.statusCode !== 200) {
    console.log("Gemini API error:", res.statusCode, toString(res.body))
    return e.json(502, { answer: "Sorry, the assistant is unavailable right now." })
  }

  const text =
    (res.json && res.json.candidates && res.json.candidates[0] &&
      res.json.candidates[0].content && res.json.candidates[0].content.parts &&
      res.json.candidates[0].content.parts[0] && res.json.candidates[0].content.parts[0].text) ||
    "Sorry, I could not answer that."
  return e.json(200, { answer: text })
}, $apis.requireAuth())

// Report an AI answer: POST /api/chat/report { "question", "answer", "reason", "note" }
routerAdd("POST", "/api/chat/report", (e) => {
  const body = e.requestInfo().body
  const question = String(body.question || "").slice(0, 500)
  const answer = String(body.answer || "").slice(0, 2000)
  const reason = String(body.reason || "other").slice(0, 120)
  const note = String(body.note || "").slice(0, 500)

  if (!answer) return e.json(400, { ok: false, error: "Missing answer to report." })

  const reporterId = e.auth ? e.auth.id : ""
  const payload = {
    reporter: reporterId,
    question: question,
    answer: answer,
    reason: reason,
    note: note,
    reported_at: new Date().toISOString(),
  }

  console.log("[chat_report]", JSON.stringify(payload))

  // Persist to chat_reports collection if the admin has created one.
  try {
    const col = $app.findCollectionByNameOrId("chat_reports")
    if (col) {
      const record = new Record(col)
      record.set("reporter", reporterId)
      record.set("question", question)
      record.set("answer", answer)
      record.set("reason", reason)
      record.set("note", note)
      $app.save(record)
    }
  } catch (_) {}

  return e.json(200, { ok: true })
}, $apis.requireAuth())
