# Privacy Policy for Smart Calc

**Effective Date:** November 28, 2026  
**Package ID:** `com.krish.calc`

## 1. Overview
Smart Calc respects your privacy. All notes, calculations, custom variables, user-defined functions, folders, version histories, and settings are stored locally on your device. Smart Calc does not contain third-party analytics SDKs, advertising SDKs, or user-tracking mechanisms.

## 2. Information Storage & Local Security
- **Calculator Notes & Settings:** Stored strictly in your device's local app storage. You may export, copy, or restore your notes and settings as JSON files at your discretion.
- **Passcode & Biometrics:** Optional 4-digit passcode settings are stored locally. When biometric unlock is enabled, authentication is handled directly by the Android BiometricPrompt API (`USE_BIOMETRIC`). Smart Calc never reads, stores, or transmits your biometric templates.

## 3. Network Access (`INTERNET`)
- **Currency Exchange Rate Updates:** When you refresh currency exchange rates or perform currency conversions, Smart Calc requests public exchange rate data from `open.er-api.com` (fiat rates) and CoinGecko's public API (cryptocurrency prices). Only standard network HTTP request metadata required to return exchange rates is involved; no personal data, notes, or device identifiers are sent.

## 4. Optional Device Permissions
- **Microphone (`RECORD_AUDIO`):** Used strictly when you tap the Voice Typing mic button (speech-to-text input via your device's speech recognition service) or the Record Voice Note button (saving local audio clips attached to your notes). Smart Calc never accesses the microphone in the background or uploads your recorded audio clips to developer servers.
- **Display Over Other Apps (`SYSTEM_ALERT_WINDOW`), Foreground Service (`FOREGROUND_SERVICE` / `FOREGROUND_SERVICE_SPECIAL_USE`), & Notifications (`POST_NOTIFICATIONS`):** Used solely if you explicitly enable the Floating Widget mode so you can calculate over other apps with a persistent control notification.
- **Vibrate (`VIBRATE`) & Keep Screen On (`WAKE_LOCK`):** Used only when haptic keypad feedback or "No Screen Timeout" is toggled on in Settings.

## 5. Contact
For privacy or support inquiries regarding **Smart Calc** (`com.krish.calc`), please contact the developer through the support contact listed on the Google Play Store page or via [github.com/krishnareddysajjala0-pixel/Smart-Calc/issues](https://github.com/krishnareddysajjala0-pixel/Smart-Calc/issues).
