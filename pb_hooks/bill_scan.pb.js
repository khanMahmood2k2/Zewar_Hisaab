/// <reference path="../pb_data/types.d.ts" />
// Bill & quote scanner endpoint:
//   POST /api/bill/scan  { "fileBase64": "...", "mimeType": "image/jpeg|image/png|image/webp|application/pdf" }
// Uses Gemini multimodal vision/PDF extraction so the API key stays strictly on the server.
// The Flutter app's BillCalculator performs all exact arithmetic.

routerAdd("POST", "/api/bill/scan", (e) => {
  const body = e.requestInfo().body
  const fileBase64 = String(body.fileBase64 || "").trim()
  const mimeType = String(body.mimeType || "image/jpeg").trim().toLowerCase()

  const allowedTypes = [
    "image/jpeg",
    "image/jpg",
    "image/png",
    "image/webp",
    "application/pdf",
  ]
  if (allowedTypes.indexOf(mimeType) === -1) {
    return e.json(400, { ok: false, error: "Unsupported file type. Upload a photo or PDF." })
  }
  if (!fileBase64) {
    return e.json(400, { ok: false, error: "Missing file content." })
  }
  // ~6 MB raw file is ~8 MB base64.
  if (fileBase64.length > 9000000) {
    return e.json(413, { ok: false, error: "File is too large. Please keep it under 6 MB." })
  }

  let apiKey = $os.getenv("GEMINI_API_KEY")
  if (!apiKey) {
    try {
      const envText = toString($os.readFile(".env"))
      const match = envText.match(/^GEMINI_API_KEY\s*=\s*(.+)$/m)
      if (match) apiKey = match[1].trim().replace(/^["']|["']$/g, "")
    } catch (_) {}
  }
  if (!apiKey) {
    return e.json(500, { ok: false, error: "Server is missing GEMINI_API_KEY." })
  }

  const normalizedMime = mimeType === "image/jpg" ? "image/jpeg" : mimeType

  const prompt =
    "Extract fields from this Pakistani gold jewellery bill, receipt, or shop quote. " +
    "Handle English, Urdu, or Roman Urdu text and handwritten notes if readable. " +
    "Return ONLY valid JSON with these exact keys (use null for anything missing or unreadable, " +
    "never invent numbers, and do NOT do arithmetic): " +
    '{"shop_name": string|null, "tola": number|null, "masha": number|null, "ratti": number|null, ' +
    '"grams": number|null, "karat": 24|22|21|18|null, "rate_per_tola_24k": number|null, ' +
    '"making_percent": number|null, "making_amount": number|null, "wastage_percent": number|null, ' +
    '"stones_cost": number|null, "shop_total": number|null, "notes": string|null}. ' +
    "If a rate is printed for 22K or 21K instead of 24K, mention it in notes and leave rate_per_tola_24k null unless 24K rate is explicitly shown. " +
    "Keep numeric values plain numbers without commas or currency symbols (e.g. 398500, not 'Rs 398,500')."

  const requestPayload = JSON.stringify({
    contents: [
      {
        role: "user",
        parts: [
          { text: prompt },
          {
            inlineData: {
              mimeType: normalizedMime,
              data: fileBase64,
            },
          },
        ],
      },
    ],
    generationConfig: {
      temperature: 0,
      responseMimeType: "application/json",
    },
  })

  let res = $http.send({
    url:
      "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=" +
      apiKey,
    method: "POST",
    headers: { "content-type": "application/json" },
    body: requestPayload,
    timeout: 35,
  })

  // Retry once on transient overload (503 / 429).
  if (res.statusCode === 503 || res.statusCode === 429) {
    res = $http.send({
      url:
        "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=" +
        apiKey,
      method: "POST",
      headers: { "content-type": "application/json" },
      body: requestPayload,
      timeout: 35,
    })
  }

  if (res.statusCode !== 200) {
    console.log("[bill_scan] Gemini error:", res.statusCode, toString(res.body))
    return e.json(502, { ok: false, error: "Could not scan this file right now. Please try again." })
  }

  const rawText =
    (res.json && res.json.candidates && res.json.candidates[0] &&
      res.json.candidates[0].content && res.json.candidates[0].content.parts &&
      res.json.candidates[0].content.parts[0] && res.json.candidates[0].content.parts[0].text) ||
    ""

  if (!rawText) {
    return e.json(422, { ok: false, error: "No readable text found in this bill." })
  }

  let parsed = null
  try {
    const cleaned = rawText.replace(/^```json\s*/i, "").replace(/```$/i, "").trim()
    parsed = JSON.parse(cleaned)
  } catch (err) {
    console.log("[bill_scan] JSON parse failed:", rawText)
    return e.json(422, { ok: false, error: "Could not read structured bill values from this file." })
  }

  return e.json(200, { ok: true, data: parsed })
}, $apis.requireAuth())
