# Google Play Console Submission Package — Smart Calc

## 1. App Identity & Versioning
- **App Name:** `Smart Calc` (10 / 30 chars)
- **Package / Application ID:** `com.krish.calc`
- **Version:** `1.2.3+6` (`versionCode = 6`, `versionName = "1.2.3"` in `pubspec.yaml`)
- **SDK Targets:** `compileSdk = 36`, `targetSdk = 36`, `minSdk = 24` (satisfies Google Play API 35+ target requirement)
- **Release Signing:** Configured via `android/key.properties` -> `android/app/smart-calc-upload.jks` (`alias: upload`, 2048-bit RSA, valid until 2054; both excluded from Git via `android/.gitignore`).
  - **Upload Key SHA-1:** `D7:3B:1F:F8:CF:49:6E:7D:2B:5C:74:83:0A:DF:C9:F0:D8:A3:5C:C8`
  - **Upload Key SHA-256:** `3C:3E:BD:04:29:10:D9:2B:AB:45:A9:8C:DC:DB:F0:DE:9B:27:25:7E:11:02:6E:E0:EB:FF:46:33:DD:98:58:FA`

> **Important:** Back up `android/app/smart-calc-upload.jks` and `android/key.properties` safely offline. Google Play requires the same upload key for future releases.

---

## 2. Building the Signed Release App Bundle (`.aab`)
Google Play requires an `.aab` bundle built in release mode:
```bash
flutter build appbundle --release
```
Output path when run on an unrestricted build host / CI runner:
`build/app/outputs/bundle/release/app-release.aab`

*(Note: On hosts where Windows Application Control blocks Flutter's `gen_snapshot.EXE`, run `flutter build appbundle --release` from an unrestricted Windows/macOS/Linux workstation or CI pipeline with `android/key.properties` and `smart-calc-upload.jks` provided.)*

---

## 3. Store Listing Copy (Ready to Paste)
- **Category:** Tools / Productivity
- **Short Description (74 / 80 chars):**
  `Notepad math calculator with live totals, variables, units & currencies.`
- **Full Description:**
  Smart Calc is a real-time notepad-style calculator built for everyday budgets, shopping comparisons, engineering math, unit conversions, and currency tracking.

  **Key Features**
  - **Real-Time Multi-Line Sheet:** Type notes and math naturally together—every line calculates automatically with a running Total at the bottom.
  - **Variables & Line References:** Tap any line number (`$1`, `$2`, or `#1`) to reference previous answers; line numbers automatically update when lines shift.
  - **Subtotals, Tax & Comments:** Prefix labels with `:`, add inline notes with `;` or `//`, mark intermediate lines with `@`, use `Subtotal`, and tap any answer for Hex/Binary/Octal and Tax-Included/Excluded breakdowns.
  - **Percentages & Financials:** Native support for `1000 + 8%`, `2500 - 20%`, `(8% + 2%)`, combinatorics (`n!`, `nPr`, `nCr`), bitwise ops, trig (`sin`, `cos`, `tan` in Deg/Rad/Grad), aggregates (`sum`, `avg`, `median`, `stdev`), and financial functions (`pmt`, `fv`, `pv`, `nper`, `rate`).
  - **Unit & Currency Converter:** Built-in converters across 10 unit categories and 156+ world currencies plus major crypto assets with live refresh.
  - **Custom Keypads & JS Functions:** Phone `5×4` and Tablet `10×4` keypads, seamless `123` math / `ABC` text keyboard switching, swipe/long-press sub-actions, custom keypad layouts, and user-defined JavaScript functions.
  - **Voice Typing & Audio Notes:** Dictate notes and spoken calculations hands-free via microphone voice typing, or record voice memos saved alongside any text note for instant playback.
  - **Organized & Private:** Folders, drafts, version history restore, Trash recovery, floating calculator widget, 4-digit passcode/biometric lock, and customizable Light & Dark themes.

---

## 4. Store Graphic Assets (in `play_store/`)
- **Hi-Res Icon (512×512):** `play_store/icon_512x512.png`
- **Feature Graphic (1024×500):** `play_store/feature_graphic_1024x500.png`
- **Phone Screenshots (1080×2400):** `play_store/screenshots/*.png` (6 screenshots)

---

## 5. Play Console Declarations Checklist
- **Privacy Policy:** Host `play_store/PRIVACY_POLICY.md` at a public HTTPS URL and paste the URL in **App content → Privacy policy**.
- **Ads:** No (`This app does not contain ads`).
- **App Access:** All functionality accessible without login (`No restricted access`).
- **Data Safety:**
  - *Does your app collect or share any of the required user data types?* **No** (All notes, files, and settings stay local; public currency API fetches exchange rates without user/device data).
- **Foreground Service (`FOREGROUND_SERVICE_SPECIAL_USE`) Declaration:**
  - Category / Use case: Floating utility overlay widget (`SYSTEM_ALERT_WINDOW`) started only when the user enables "Floating widget" in Settings/Drawer to perform quick calculations over other apps, with a clear ongoing notification and close button.
  - Include a short screen recording showing toggling Floating Widget on/off if requested in Play Console App Content.

---

## 6. Release Notes (`v1.2.3`, `versionCode = 6`) — Ready to Paste (≤ 500 chars)
```xml
<en-US>
• Top bar currency selector (defaults to ₹ INR) with auto regional number formatting across 160+ currencies.
• Toolbar Undo/Redo, Bold ("B"), long-press Total copy & quick Result copy; defaults round to 2 decimals.
• Live PNG/A4 PDF Print Preview (shop header & date) + Text/Image/PDF in Share to WhatsApp.
• Saved Files search, pinning & Total previews; voice language switcher & spoken symbols (into, by, comma, <, >).
</en-US>
```
