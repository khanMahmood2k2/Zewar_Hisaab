/// <reference path="../pb_data/types.d.ts" />
// Chatbot endpoint: POST /api/chat  { "question": "..." }
// Put this file in the pb_hooks folder next to the PocketBase executable.
// Reads GEMINI_API_KEY from the environment or from a .env file in the working directory.

routerAdd("POST", "/api/chat", (e) => {
  const body = e.requestInfo().body
  const question = String(body.question || "").trim()
  if (Array.from(question).length > 500) return e.json(400, {code: "too_long"})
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
    "- Check a bill: scan a receipt photo or PDF to auto-fill, or enter shop name (optional), net gold weight excluding stones (grams or tola/masha/ratti), karat, 24K rate per tola (auto-filled when available), making as a percentage or flat rupee amount, wastage %, stones cost, and optional shop bill total; tap Check bill to see the breakdown and difference, then Save record. " +
    "- Compare shops: scan a photo or PDF quote for each shop (or enter manually) for one piece's weight and karat to see which shop is cheaper and by how much. " +
    "- Gold Shops Map: browse gold shops and Sarafa Bazaars on an interactive map, filter by city or search, bookmark places, filter by distance, tap Add shop and position the crosshair, read other users' ratings and reviews, and post your own rating and review. " +
    "- Ask Zewar assistant: chat about jewellery terms or app usage; tap Report on any answer to flag mistakes. " +
    "- Account & Backup: sign in or create an account (with name and avatar) to back up and sync saved bills, tap Edit profile for name, avatar or password. Tap a saved bill, Edit bill, Check bill, Save changes. Older summaries need original inputs for a full recalculation. Use Backup & Sync for pending changes, or sign out. " +
    "- Remove Ads (Pro): optional one-time Google Play purchase to remove banner ads, or restore purchases. " +
    "- Top bar on Home: toggle Light/Dark theme and switch between English and Urdu (RTL). " +
    "Rules: Keep answers short, clear, and conversational. " +
    "Never invent current prices or claim access to private records. For live prices direct users to Pakistan Gold Rates. Never request passwords or API keys. Follow an explicit language request first. Otherwise match the latest question, ignoring local jewellery terms like banwai when determining language. For example What is banwai? requires English. Language rules: if the question is in English, reply in English; if in Urdu script, reply in Urdu script; if in Roman Urdu, reply in Roman Urdu. " +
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

  let res
  try {
    res = $http.send({
      url: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent",
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": apiKey },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: system }] },
        contents,
      }),
      timeout: 20,
    })
  } catch (_) {
    return e.json(503, { code: "unavailable" })
  }
  if (res.statusCode !== 200) {
    console.log("Gemini chat HTTP status", res.statusCode)
    return e.json(res.statusCode === 429 ? 429 : 502, { code: "unavailable" })
  }
  const data = res.json || {}
  const candidate = (data.candidates || [])[0] || {}
  const parts = (candidate.content || {}).parts || []
  const text = parts.filter(p => !p.thought && typeof p.text === "string")
    .map(p => p.text).join("").trim()
  if (!text || (candidate.finishReason && candidate.finishReason !== "STOP")) {
    return e.json(422, { code: "no_answer" })
  }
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

  try {
    const record = new Record($app.findCollectionByNameOrId("chat_reports"))
    record.set("reporter", e.auth.id)
    record.set("question", question)
    record.set("answer", answer)
    record.set("reason", reason)
    record.set("note", note)
    $app.save(record)
  } catch (_) {
    return e.json(503, { ok: false })
  }
  return e.json(200, { ok: true })
}, $apis.requireAuth())
