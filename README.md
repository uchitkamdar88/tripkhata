# TripKhata

Offline-first Indian Rupee (`₹`) group-trip expense accounting and settlement app for Android.

- **Package ID:** `com.tripkhata.app`
- **Minimum Android SDK:** `23` (Android 6.0+)
- **Offline & Zero Cost:** ₹0 budget, zero cloud services, zero ads/analytics, and zero `INTERNET` permission in release builds.
- **Currency & Precision:** INR (`₹`) only. Every monetary amount is stored and computed in integer **paise** (`int`) using largest-remainder allocation—never `double`.

## Features

- **Local Profile Setup:** Name + avatar color stored locally (Gujarati, Hindi, and emoji supported).
- **Trip Management:** Upcoming, Ongoing, Completed, and Ended (permanently read-only) lifecycles; max 60-day range; minimum 2 members; guest members supported; blocks deleting members who have recorded expenses or settlements.
- **Daily Ledger:** Every calendar date in the trip range is represented; empty days are valid (`No shared expenses on this day`). Search and filter by member or category.
- **Flexible Shared Expenses:** 8 categories, 3 payment modes (`Cash`, `UPI`, `Card`), single or multiple payers, 4 split modes (`Equal`, `Exact ₹`, `%`, `Shares`), live remainder validation (`₹X left to assign`), edit, delete with confirmation + Undo snackbar, and audit timestamps.
- **Settle Up & Insights:** Greedy minimal-transfer settlement solver, partial payments, duplicate mark-paid guard, Hero *Final cost per person* card (distinguishing actual cost from group average), category donut chart, and member comparison bar chart (`fl_chart`).
- **Exports & Data Safety:** Multi-page offline PDF report (Preview, Save, Share) with embedded ₹ + Devanagari + Gujarati fonts, CSV export, and versioned JSON Backup/Restore (preview counts + Replace or Merge inside a single SQLite transaction).

## Build Instructions

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter build apk --release
```

Output release APK:
`build/app/outputs/flutter-apk/app-release.apk`

## Installing on Android

### Option 1: Via `adb` (USB Debugging)
```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### Option 2: Manual Copy
1. Copy `build/app/outputs/flutter-apk/app-release.apk` to your Android phone's **Downloads** folder (via USB, LocalSend, or Nearby Share).
2. Open the phone's **Files** app, tap `app-release.apk`, and allow **Install unknown apps** if prompted.
3. Keep `applicationId` (`com.tripkhata.app`) constant and increment `versionCode` in `pubspec.yaml` (`version: x.y.z+N`) for future updates.

## Release Keystore & Data Safety Warning

> [!CAUTION]
> **Back up your release keystore and `android/key.properties` immediately!**
> - Keystore path: `android/app/tripkhata-release.jks`
> - Signing config: `android/key.properties` (git-ignored)
>
> **Why this matters:** Android requires all future updates to `com.tripkhata.app` to be signed with this exact same keystore. Signing with a different key forces a full **uninstall** before installing the update, which **permanently erases all local SQLite trip data** unless the user exported a JSON backup beforehand.

## Backups

- **In-app JSON Backup:** Export from **Settings & Backup** (`Share JSON backup` or `Save to Files`) or directly from a trip's **Final Report** (`Export backup`).
- **Restore:** Pick any `tripkhata_backup_*.json` file in **Settings & Backup**, review the trip/member/expense/settlement counts, and choose **Merge** or **Replace all**.
- **Android Auto Backup:** Enabled (`android:allowBackup="true"`) with explicit `backup_rules.xml` and `data_extraction_rules.xml` covering the SQLite database and app documents directory.

## Key Dependencies

| Package | Version | Purpose |
| :--- | :--- | :--- |
| `drift` / `drift_flutter` | `^2.36.0` / `^0.3.1` | Transactional offline SQLite persistence & migrations |
| `flutter_riverpod` | `^3.5.0` | Reactive state management (`Provider`, `StreamProvider`, `Notifier`) |
| `go_router` | `^18.2.0` | Declarative route navigation |
| `fl_chart` | `^1.3.2` | Category donut and member comparison charts |
| `pdf` / `printing` | `^3.13.1` / `^5.15.1` | Offline multi-page PDF generation & print/preview |
| `share_plus` / `file_picker` | `^13.3.1` / `^13.6.1` | Native share sheet & SAF file save/pick |
| `path_provider` / `intl` / `uuid` | `^2.1.6` / `^0.20.3` / `^4.7.0` | App documents storage, Indian grouping/dates, UUIDs |

## Flutter Web Compatibility Assessment

Android remains the primary target. If a Flutter Web build (e.g. via Netlify/Vercel) is desired later:
- **Compatible as-is:** `flutter_riverpod`, `go_router`, `fl_chart`, `intl`, `uuid`, `pdf`, `printing` (browser print/PDF), `share_plus` (Web Share / download fallback), `file_picker` (bytes-based).
- **Requires Web adaptation:**
  - `drift_flutter` + `sqlite3`: Web requires adding `sqlite3.wasm` and `drift_worker.js` to `web/` (using IndexedDB/OPFS instead of native Android SQLite).
  - `dart:io` `File` / `path_provider`: Receipt photos (`Image.file`, `Directory`), CSV/PDF/JSON temp-file sharing (`File(...)`) currently use `dart:io` and must be swapped to `Uint8List` / in-memory bytes & browser download on Web.
