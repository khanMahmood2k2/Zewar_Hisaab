# Zewar Hisaab — Demo Voice-Over & Subtitle Script (for Gemini)

## Prompt to give Gemini (paste this, then attach `ZewarHisaab-demo.mp4`)

> You are a narrator for a university project demo. I am attaching a screen recording of my Android app **Zewar Hisaab**.
> 1. Watch the video and write a clear English voice-over that matches the on-screen action, using the timeline below as the guide.
> 2. Generate a natural, calm, professional voice-over audio track and combine it with the video.
> 3. Burn in **subtitles** that match the spoken words exactly (white text, dark outline, bottom-centre, max two lines, 4–7 seconds each). Also give me the subtitles as a separate `.srt` file.
> 4. Keep the tone suitable for presenting to a teacher. Do not invent features that are not shown.

## About the app (context for the narrator)

Zewar Hisaab ("Jewellery Account") helps Pakistani gold-jewellery buyers **check a jewellery bill before they pay**. It understands local units (tola, masha, ratti) and purity (24K, 22K, 21K, 18K), shows the daily Sarafa Bazaar gold rate, finds jewellery shops on a map with directions, and has an AI assistant for jewellery terms. Built with **Flutter**, **PocketBase** backend, and **Gemini** (server-side) for bill scanning and chat.

## Timeline & narration (approx. times; adjust to the video)

| Time | On screen | Narration / subtitle |
|---|---|---|
Timings match `tool/demo_walkthrough.sh` (about 2 min 15 s). Adjust to the real video.

| Time | On screen | Narration / subtitle |
|---|---|---|
| 0:00–0:05 | Home screen with today's Pakistan gold rate card | "This is Zewar Hisaab, an app that helps Pakistani buyers check their jewellery bill before paying. The home screen shows today's 24-karat Sarafa Bazaar rate per tola, updated daily at noon." |
| 0:05–0:13 | Rates screen (24K/22K/21K/18K, silver) | "Tapping the card shows the full board: 24, 22, 21 and 18 karat gold, plus silver, per tola, ten grams and one gram." |
| 0:13–0:23 | Check a bill form, Scan bill sheet, gallery picker | "Next, Check a bill. Instead of typing everything by hand, I can scan a photo of the bill from my gallery." |
| 0:23–0:40 | Fields auto-fill after scan, scroll through charges | "The app sends the photo to a secure server that uses Gemini to read the shop name, weight, purity, making charges, wastage, stones and the shop total, and fills the form automatically. I can review every value before continuing." |
| 0:40–0:55 | Tap Check bill, breakdown screen | "Now I tap Check bill. All the maths is done inside the app, not by the AI. The breakdown shows gold value, making, wastage, stones and the total. Note: this sample bill is from an Indian shop in rupees, so it is only used to demonstrate scanning; the difference shown is not a real overcharge." |
| 0:55–1:08 | Gold Shops Map loading, shop card | "The Gold Shops Map lists over a thousand jewellers across Pakistan. It shows my live location and the nearest shop." |
| 1:08–1:15 | Directions screen (Your location → shop, Drive/Bike/Walk) | "Tapping Directions shows the fastest route and travel time by car, bike or on foot." |
| 1:15–1:35 | Tap start field, Choose on map, move pin, Use this location | "I can also start from a different place instead of my current location: search a place, or choose on the map by dropping a pin." |
| 1:35–1:48 | Route preview on map with green start pin | "The route is drawn from my chosen starting point, shown with a green pin, to the jeweller." |
| 1:48–2:10 | Ask Zewar assistant, question and answer | "Finally, the Zewar assistant explains jewellery terms in English, Urdu or Roman Urdu. Here I ask what making charges are, and it answers in simple language." |
| 2:10–2:15 | Back to home | "Zewar Hisaab: check the bill, find a jeweller, get directions and understand the terms, all in one app. Thank you." |

## Optional Urdu narration

Ask Gemini: *"Also produce the same voice-over and subtitles in Urdu (RTL, Nastaliq-style font) as a second version."*
