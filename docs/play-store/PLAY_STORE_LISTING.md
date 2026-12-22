# Google Play Store Publishing Pack — CodeNeo

Everything below is tailored to CodeNeo (`com.codeneo`, v`1.0.0+1`) and grounded in the actual codebase. Copy and paste each section into the corresponding Google Play Console page.

> **Before publishing:** replace `[YOUR_SUPPORT_EMAIL]` in [`docs/privacy-policy.html`](../privacy-policy.html) and push to GitHub, then enable **GitHub Pages** (`Settings → Pages → Branch: main, Folder: /docs`).

---

## 1. Main Store Listing

### App name *(max 30 chars — 7 used)*
```
CodeNeo
```

### Short description *(max 80 chars — 78 used)*
```
Track Codeforces, LeetCode & CodeChef contests, reminders, ratings & heatmaps.
```

### Full description *(max 4,000 chars)*
```
CodeNeo brings your competitive programming schedule, ratings, and daily coding activity together in one clean, dark-mode Android app.

UPCOMING CONTESTS IN ONE PLACE
• Browse live and upcoming contests across Codeforces, LeetCode, and CodeChef
• Filter by platform with a single tap
• See exact start times in your local timezone plus UTC
• Live countdowns to the next contest
• Open contest registration pages directly in your browser
• Export any contest to your device’s calendar app as a draft event before saving

RELIABLE CONTEST REMINDERS
• Local notifications before contests start
• Per-platform alert controls (Codeforces, LeetCode, CodeChef)
• Reminders stay scheduled offline and reschedule automatically after a reboot
• Tap any reminder to open the contest page

RATINGS, HISTORY & FRIENDS
• Connect your public Codeforces, LeetCode, and CodeChef handles (optional)
• View current ratings, solved counts, acceptance rates, and rated contest history
• Weekly performance summary across connected platforms
• Add friends locally and compare ratings within each platform

ACTIVITY HEATMAPS & HOME SCREEN WIDGETS
• Combined and per-platform submission activity heatmaps
• Full 365-day Codeforces heatmap with Local time and Public (UTC+3) modes
• Home screen widget for the next upcoming contest
• Home screen widget for your recent submission activity & streak
• Built-in offline caching with last-synced timestamps

PRIVACY FIRST
• No account creation, no ads, and no tracking
• Handles, stats, and preferences stay locally on your device
• Connects directly to public Codeforces, LeetCode, and CodeChef endpoints

CodeNeo is an independent app and is not affiliated with, endorsed by, or sponsored by Codeforces, LeetCode, or CodeChef.
```

### Store settings
- **App or game:** App
- **Free or paid:** Free
- **Category:** Productivity *(or Education)*
- **Tags:** Productivity, Coding, Education
- **Email address:** Your public support email
- **Website (optional):** `https://github.com/KaustavBhalla/codeNeo`
- **External marketing:** Optional (your choice)

### Graphics & Screenshots
| Asset | Play Console Requirement | Ready File |
|---|---|---|
| App icon | `512 × 512` PNG, 32-bit, ≤ 1 MB | [`docs/play-store/assets/app-icon-512x512.png`](assets/app-icon-512x512.png) |
| Feature graphic | `1024 × 500` PNG/JPEG, no alpha, ≤ 15 MB | [`docs/play-store/assets/feature-graphic-1024x500.png`](assets/feature-graphic-1024x500.png) |
| Phone screenshot 1 | 2–8 screenshots, 16:9 or 9:16 | [`docs/screenshots/dashboard.png`](../screenshots/dashboard.png) |
| Phone screenshot 2 | — | [`docs/screenshots/alerts.png`](../screenshots/alerts.png) |
| Phone screenshot 3 | — | [`docs/screenshots/widget.png`](../screenshots/widget.png) |

*(Optional: add 1–2 more screenshots from your phone — Profile heatmap & Rankings/Friends — for an even stronger listing.)*

---

## 2. Privacy Policy URL

After enabling GitHub Pages on `main` / `/docs`, your HTTPS URL will be:
```
https://kaustavbhalla.github.io/codeNeo/privacy-policy.html
```
*(Verify it loads with `200 OK` in an incognito tab before pasting it into Play Console.)*

---

## 3. App Content Declarations

| Play Console Section | Answer |
|---|---|
| **Privacy policy** | `https://kaustavbhalla.github.io/codeNeo/privacy-policy.html` |
| **Ads** | **No**, my app does not contain ads |
| **App access** | **All functionality is available without special access** (handles are optional; no login) |
| **Content rating (IARC)** | Category: *Utility, Productivity, Communication, or Other* → answer **No** to all violence/sexual/gambling/user-interaction questions → rating **Everyone / PEGI 3** |
| **Target audience & content** | **13–15, 16–17, 18+** *(or just **18+** to avoid any Families policy prompts)*; Appeal to children: **No** |
| **News app** | **No** |
| **COVID-19 contact tracing / status** | **No** |
| **Financial features** | **My app doesn't provide any financial features** |
| **Health apps** | **My app doesn't have any health features** |
| **Government apps** | **No** |
| **Advertising ID** | **No** |
| **Data safety** | See Section 4 below |
| **Exact alarm (`USE_EXACT_ALARM`)** | Removed from manifest (`SCHEDULE_EXACT_ALARM` only — no declaration required) |

---

## 4. Data Safety Form

- **Does your app collect or share any of the required user data types?** → **No**
  - CodeNeo has **no developer backend**, no accounts, no analytics, no crash-reporting SDK, and no ad SDK.
  - User-entered handles, cached contest schedules, ratings, heatmaps, and reminder preferences remain **locally on the device** (`shared_preferences`).
  - Public API calls go directly from the user's device to `codeforces.com`, `leetcode.com`, and `www.codechef.com` using public endpoints.
- **Note:** If Play Console asks you to confirm that all data transmission uses HTTPS, **Yes** — all three platform endpoints in `ApiConstants` use `https://`.

---

## 5. Trader Status Banner (EU Digital Services Act)

Your Play Console dashboard shows a top banner: **"Declare your trader status"**.
- If CodeNeo is a **free, personal/hobby app** with no ads, in-app purchases, subscriptions, or commercial sales → select **Non-trader** (verify against Google's definition for your own situation).
- If you operate as a business / monetize commercially → select **Trader** and provide required public contact details.

---

## 6. Permission Review Before Production (`USE_EXACT_ALARM`)

Your merged release manifest currently includes both:
- `android.permission.SCHEDULE_EXACT_ALARM`
- `android.permission.USE_EXACT_ALARM`

Google Play **strictly restricts `USE_EXACT_ALARM`** to apps whose core functionality is an alarm clock, timer, or calendar. Contest-reminder apps are often rejected in review for declaring `USE_EXACT_ALARM` without qualifying.
- **Recommended before review:** check whether `flutter_local_notifications` + `SCHEDULE_EXACT_ALARM` alone meets your reminder needs, and remove `USE_EXACT_ALARM` from `android/app/src/main/AndroidManifest.xml` (or be prepared to justify it in Play Console's declaration form).

---

## 7. Release Notes (`en-US`, max 500 chars)

```
Initial release of CodeNeo!

• Track live and upcoming Codeforces, LeetCode, and CodeChef contests
• Local contest reminders with per-platform alert controls and reboot persistence
• Optional profile tracking for ratings, solved counts, and rated contest history
• Friends list with live rating comparisons
• Combined & 365-day Codeforces activity heatmaps (Local & UTC+3)
• Android home screen widgets for your next contest and activity heatmap
• Offline caching with last-synced timestamps
```

---

## 8. First Upload & Production Access Checklist

1. [ ] Replace `[YOUR_SUPPORT_EMAIL]` in [`docs/privacy-policy.html`](../privacy-policy.html), commit & push, and enable GitHub Pages (`main` / `/docs`).
2. [ ] Decide whether to remove `USE_EXACT_ALARM` from [`AndroidManifest.xml`](../../android/app/src/main/AndroidManifest.xml).
3. [ ] Back up `android/app/upload-keystore.jks` + both passwords outside this laptop.
4. [ ] Complete the **App Content**, **Store Listing**, and **Trader status** forms using sections 1–5 above.
5. [ ] Upload `build/app/outputs/bundle/release/app-release.aab` (`com.codeneo`, `1.0.0+1`) to **Internal testing** first and install via Play Store link to verify Play-signed build.
6. [ ] Add the 5 secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `PLAY_SERVICE_ACCOUNT_JSON`) to the **`play-store`** GitHub Environment so future `v*` tag pushes publish automatically via [`.github/workflows/release.yml`](../../.github/workflows/release.yml).
7. [ ] Complete the **Closed test** requirement shown on your Dashboard (for new personal Play accounts: recruit at least **12 testers** opted in for **14 continuous days**), then apply for **Production access**.
