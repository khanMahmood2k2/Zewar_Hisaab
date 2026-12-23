/// <reference path="../pb_data/types.d.ts" />
// Live Pakistan gold & silver rates endpoint + daily cron job to keep `gold_rates` populated.
// GET /api/rates/pakistan

routerAdd("GET", "/api/rates/pakistan", (e) => {
  const troyOzGrams = 31.1034768
  const tolaGrams = 11.6638

  let rate24k = 0
  let silverPerTola = null
  let xauUsd = null
  let usdPkr = null
  let source = "live_market"
  let updatedAt = new Date().toISOString()

  // Fetch live international spot gold, silver, and USD/PKR exchange rate.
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
      rate24k = Math.round((xauUsd / troyOzGrams) * usdPkr * tolaGrams)
      if (xauRes.json.updatedAt) updatedAt = String(xauRes.json.updatedAt)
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
    console.log("[rates] live fetch failed:", err)
  }

  // Check if an admin already published a rate in `gold_rates`; if empty and live succeeded, save it.
  try {
    const existing = $app.findRecordsByFilter("gold_rates", "", "-created", 1, 0)
    if (existing && existing.length > 0) {
      const latest = existing[0]
      const latestCreated = String(latest.get("created") || "").slice(0, 10)
      const today = new Date().toISOString().slice(0, 10)
      if (latestCreated === today || rate24k <= 0) {
        rate24k = Number(latest.get("rate_24k"))
        source = "pocketbase"
        updatedAt = String(latest.get("updated") || latest.get("created") || updatedAt)
      } else if (rate24k > 0) {
        const col = $app.findCollectionByNameOrId("gold_rates")
        const rec = new Record(col)
        rec.set("rate_24k", rate24k)
        $app.save(rec)
      }
    } else if (rate24k > 0) {
      const col = $app.findCollectionByNameOrId("gold_rates")
      const rec = new Record(col)
      rec.set("rate_24k", rate24k)
      $app.save(rec)
    }
  } catch (err) {
    console.log("[rates] gold_rates sync error:", err)
  }

  if (rate24k <= 0) {
    return e.json(503, { error: "Could not fetch live Pakistan gold rates." })
  }

  return e.json(200, {
    rate_24k: rate24k,
    silver_per_tola: silverPerTola,
    xau_usd: xauUsd,
    usd_pkr: usdPkr,
    source: source,
    updated_at: updatedAt,
  })
})

// Daily refresh at 06:00 UTC (11:00 PKT) to store the daily 24K rate in `gold_rates`.
cronAdd("daily_pakistan_gold_rate", "0 6 * * *", () => {
  try {
    const xauRes = $http.send({
      url: "https://api.gold-api.com/price/XAU",
      method: "GET",
      timeout: 10,
    })
    const fxRes = $http.send({
      url: "https://open.er-api.com/v6/latest/USD",
      method: "GET",
      timeout: 10,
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
      const rate24k = Math.round(
        (Number(xauRes.json.price) / 31.1034768) *
          Number(fxRes.json.rates.PKR) *
          11.6638
      )
      if (rate24k > 0) {
        const col = $app.findCollectionByNameOrId("gold_rates")
        const rec = new Record(col)
        rec.set("rate_24k", rate24k)
        $app.save(rec)
        console.log("[rates] Saved daily 24K rate:", rate24k)
      }
    }
  } catch (err) {
    console.log("[rates] daily cron failed:", err)
  }
})
