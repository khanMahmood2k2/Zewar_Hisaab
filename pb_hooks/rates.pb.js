/// <reference path="../pb_data/types.d.ts" />
// Daily Pakistan Sarafa Bazaar gold & silver rates endpoint + noon PKT (07:00 UTC) cron job.
// GET /api/rates/pakistan            (returns locked 12:00 PM PKT daily Sarafa rate)
// GET /api/rates/pakistan?refresh=1  (forces re-fetch from Sarafa source & updates today's row)
//
// Primary source: pakgold.net (Rawalpindi-Islamabad Sarafa Bazaar 24K Rawa rate per tola).
// Fallback: international spot (api.gold-api.com XAU + open.er-api.com USD/PKR).
// Pakistan Standard Time (PKT) is UTC+5 year-round (no DST), so 12:00 PM PKT = 07:00 UTC.
// Note: PocketBase isolates each routerAdd/cronAdd handler in its own JS VM, so helpers live inline.

routerAdd("GET", "/api/rates/pakistan", (e) => {
  const troyOzGrams = 31.1034768
  const tolaGrams = 11.6638
  const forceRefresh = String(e.requestInfo().query.refresh || "") === "1"

  const now = new Date()
  const todayNoonUtc = new Date(Date.UTC(
    now.getUTCFullYear(),
    now.getUTCMonth(),
    now.getUTCDate(),
    7, 0, 0, 0
  ))
  const lastNoon = now.getTime() >= todayNoonUtc.getTime()
    ? todayNoonUtc
    : new Date(todayNoonUtc.getTime() - 24 * 60 * 60 * 1000)
  const nextNoon = new Date(lastNoon.getTime() + 24 * 60 * 60 * 1000)
  const lastNoonPb = lastNoon.toISOString().replace("T", " ")

  // 1. Check if `gold_rates` already has a rate saved at/after the most recent 12:00 PM PKT.
  let latestRec = null
  try {
    const existing = $app.findRecordsByFilter("gold_rates", "", "-created", 1, 0)
    if (existing && existing.length > 0) latestRec = existing[0]
  } catch (err) {
    console.log("[rates] query gold_rates failed:", err)
  }

  const latestCreated = latestRec ? String(latestRec.get("created") || "") : ""
  const hasCurrentCycleRate = !forceRefresh && latestRec !== null && latestCreated >= lastNoonPb

  // 2. Fetch Sarafa Bazaar 24K rate from pakgold.net (when rolling over or forcing refresh).
  let sarafaRate24k = 0
  if (!hasCurrentCycleRate) {
    try {
      const sarafaRes = $http.send({
        url: "https://pakgold.net/",
        method: "GET",
        headers: {
          "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
        },
        timeout: 10,
      })
      if (sarafaRes.statusCode === 200) {
        const html = toString(sarafaRes.body)
        // Primary match: meta description "24K Rs 395,419/tola"
        let match = html.match(/24K\s*Rs\.?\s*([0-9][0-9,]{4,8})\s*\/\s*tola/i)
        if (!match) {
          match = html.match(/24K\s*Rs\.?\s*([0-9][0-9,]{4,8})\s+per\s+tola/i)
        }
        if (match) {
          const parsed = Number(match[1].replace(/,/g, ""))
          if (parsed >= 100000 && parsed <= 2000000) {
            sarafaRate24k = Math.round(parsed)
          }
        }
      }
    } catch (err) {
      console.log("[rates] sarafa fetch failed:", err)
    }
  }

  // 3. Fetch spot market metadata (silver, international XAU/oz, USD/PKR) + fallback rate.
  let spotRate24k = 0
  let silverPerTola = null
  let xauUsd = null
  let usdPkr = null
  let spotUpdatedAt = now.toISOString()

  try {
    const xauRes = $http.send({
      url: "https://api.gold-api.com/price/XAU",
      method: "GET",
      timeout: 8,
    })
    const fxRes = $http.send({
      url: "https://open.er-api.com/v6/latest/USD",
      method: "GET",
      timeout: 8,
    })

    if (
      xauRes.statusCode === 200 &&
      xauRes.json &&
      xauRes.json.price &&
      fxRes.statusCode === 200 &&
      fxRes.json &&
      fxRes.json.rates &&
      fxRes.json.rates.PKR
    ) {
      xauUsd = Number(xauRes.json.price)
      usdPkr = Number(fxRes.json.rates.PKR)
      spotRate24k = Math.round((xauUsd / troyOzGrams) * usdPkr * tolaGrams)
      if (xauRes.json.updatedAt) spotUpdatedAt = String(xauRes.json.updatedAt)
    }

    const xagRes = $http.send({
      url: "https://api.gold-api.com/price/XAG",
      method: "GET",
      timeout: 6,
    })
    if (xagRes.statusCode === 200 && xagRes.json && xagRes.json.price && usdPkr) {
      silverPerTola = Math.round(
        (Number(xagRes.json.price) / troyOzGrams) * usdPkr * tolaGrams
      )
    }
  } catch (err) {
    console.log("[rates] spot fetch failed:", err)
  }

  let rate24k = 0
  let source = "sarafa_bazaar"
  let updatedAt = now.toISOString()

  if (hasCurrentCycleRate) {
    rate24k = Number(latestRec.get("rate_24k"))
    source = "pocketbase"
    updatedAt = String(latestRec.get("updated") || latestRec.get("created") || spotUpdatedAt)
  } else if (sarafaRate24k > 0) {
    rate24k = sarafaRate24k
    source = "sarafa_bazaar"
    try {
      const col = $app.findCollectionByNameOrId("gold_rates")
      const rec = new Record(col)
      rec.set("rate_24k", rate24k)
      $app.save(rec)
    } catch (err) {
      console.log("[rates] save sarafa rate failed:", err)
    }
  } else if (spotRate24k > 0) {
    rate24k = spotRate24k
    source = "live_market"
    updatedAt = spotUpdatedAt
    try {
      const col = $app.findCollectionByNameOrId("gold_rates")
      const rec = new Record(col)
      rec.set("rate_24k", rate24k)
      $app.save(rec)
    } catch (err) {
      console.log("[rates] save fallback spot rate failed:", err)
    }
  } else if (latestRec !== null) {
    rate24k = Number(latestRec.get("rate_24k"))
    source = "pocketbase"
    updatedAt = String(latestRec.get("updated") || latestRec.get("created") || spotUpdatedAt)
  }

  if (rate24k <= 0) {
    return e.json(503, { error: "Could not fetch daily Pakistan Sarafa gold rates." })
  }

  return e.json(200, {
    rate_24k: rate24k,
    silver_per_tola: silverPerTola,
    xau_usd: xauUsd,
    usd_pkr: usdPkr,
    source: source,
    updated_at: updatedAt,
    next_update_at: nextNoon.toISOString(),
  })
})

// Daily refresh at 07:00 UTC = 12:00 PM noon PKT (Pakistan Standard Time, UTC+5).
cronAdd("daily_pakistan_gold_rate", "0 7 * * *", () => {
  let rate24k = 0
  // Primary: Pakistani Sarafa Bazaar 24K rate from pakgold.net
  try {
    const sarafaRes = $http.send({
      url: "https://pakgold.net/",
      method: "GET",
      headers: {
        "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
      },
      timeout: 12,
    })
    if (sarafaRes.statusCode === 200) {
      const html = toString(sarafaRes.body)
      let match = html.match(/24K\s*Rs\.?\s*([0-9][0-9,]{4,8})\s*\/\s*tola/i)
      if (!match) {
        match = html.match(/24K\s*Rs\.?\s*([0-9][0-9,]{4,8})\s+per\s+tola/i)
      }
      if (match) {
        const parsed = Number(match[1].replace(/,/g, ""))
        if (parsed >= 100000 && parsed <= 2000000) rate24k = Math.round(parsed)
      }
    }
  } catch (err) {
    console.log("[rates] cron sarafa fetch failed:", err)
  }

  // Fallback: international spot XAU + USD/PKR
  if (rate24k <= 0) {
    try {
      const xauRes = $http.send({ url: "https://api.gold-api.com/price/XAU", method: "GET", timeout: 10 })
      const fxRes = $http.send({ url: "https://open.er-api.com/v6/latest/USD", method: "GET", timeout: 10 })
      if (
        xauRes.statusCode === 200 &&
        xauRes.json &&
        xauRes.json.price &&
        fxRes.statusCode === 200 &&
        fxRes.json &&
        fxRes.json.rates &&
        fxRes.json.rates.PKR
      ) {
        rate24k = Math.round(
          (Number(xauRes.json.price) / 31.1034768) *
            Number(fxRes.json.rates.PKR) *
            11.6638
        )
      }
    } catch (err) {
      console.log("[rates] cron spot fallback failed:", err)
    }
  }

  if (rate24k > 0) {
    try {
      const col = $app.findCollectionByNameOrId("gold_rates")
      const rec = new Record(col)
      rec.set("rate_24k", rate24k)
      $app.save(rec)
      console.log("[rates] Saved 12:00 PM PKT daily Sarafa 24K rate:", rate24k)
    } catch (err) {
      console.log("[rates] daily cron save failed:", err)
    }
  }
})
