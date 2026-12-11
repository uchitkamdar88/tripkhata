# TripKhata Test & QA Report

- **Date:** 2026-12-11
- **App / Package:** TripKhata (`com.tripkhata.app`)
- **Version:** `1.0.0+3` (`versionCode = 3`)
- **Flutter / Dart:** Flutter `3.50.3` (stable) · Dart `3.14.3`

## Static Analysis & Dependency Checks

| Gate | Command | Result |
| :--- | :--- | :--- |
| Analyzer | `flutter analyze` | **0 issues** (0 errors, 0 warnings, 0 deprecation infos) |
| Dependencies | `flutter pub outdated` | All direct & dev dependencies up to date; no discontinued packages |
| Codegen | `dart run build_runner build` | Passed with 0 warnings (`app_database.g.dart`) |

## Automated Test Results (`flutter test -r expanded`)

**Total: 22 / 22 unit/DB/widget tests passed + 1 / 1 live Android device integration test passed (0 failed, 0 skipped)**

### 1. Unit Tests (`test/domain/financial_engine_test.dart`) — 15 passed
- `InrFormatter`: Indian comma grouping (`₹1,23,456.75`), signed balances (`+₹1,450`, `-₹1,250`), huge integer paise (`₹99,99,99,999.99`), input parsing & invalid/negative/3-decimal rejection.
- `SplitCalculator`: Equal split with 1, 3, and 7 members + odd paise; Exact split sum validation; Percentage split (basis points) largest-remainder allocation; Shares split largest-remainder allocation; zero/negative/empty input rejection.
- `AccountingEngine`: Multi-payer + unequal split distinguishing actual cost from group average; circular debt cancellation; 5-member greedy minimal-transfer settlement + partial payment reduction; empty-trip zero-division safety; accounting invariant assertions (`sum(paid) == total`, `sum(shares) == total`, `sum(net) == 0`, transfers clear all balances).
- `DomainValidators` & `TripModel`: Trip name (3–50 chars, Gujarati/emoji), date range (`end >= start`, max 60 days), unique member names, delete-member block when financial records exist, trip lifecycle statuses (`upcoming`, `ongoing`, `completed`, `ended`), expense date range enforcement.
- `BackupSerializer`: Full JSON round-trip with Gujarati/emoji content and rejection of corrupt payloads and newer schema versions (`schemaVersion > 1`).

### 2. Database Tests (`test/data/database_test.dart`) — 4 passed
- In-memory Drift (`NativeDatabase.memory()`) CRUD, atomic expense save, delete-member block, and post-`endTrip` write lock.
- Transaction rollback verification on foreign-key violation and out-of-range dates (no partial rows persisted).
- Real **v1 → v2 schema migration** test against a raw SQLite v1 file DB preserving legacy trips, members, and expenses while adding v2 columns (`default_split_rule`, `note`, `receipt_path`).
- File-backed SQLite persistence across DB close/reopen + backup `replace` and `merge` transactions.

### 3. Widget & Responsive Tests (`test/widget/app_flows_test.dart`) — 3 passed
- **Full offline E2E flow:** Local profile setup (empty validation + Gujarati/emoji name) → My Trips empty state → Create 3-day trip with 4 members (short name & duplicate member validation) → Add expenses on 2 days leaving 1 day empty (`No shared expenses on this day`) → Exact split remainder blocks Save until balanced + one-tap `Split equally among everyone` → Edit expense (`₹800 → ₹900`) → Delete + Undo snackbar → Members & Balances tabs → Settle Up (`Mark as paid`) → Final Report (`FINAL COST PER PERSON`, `Trip insights`) → `End Trip` warning & lock → Offline multi-page PDF generation (`20,150` bytes, `%PDF-` header verified) → JSON backup export, DB wipe, restore, and read-only lock verification.
- **Responsive narrow phone (`320dp`, `1.3x` text scale, Dark theme, Gujarati/emoji):** Zero `RenderFlex` overflow exceptions on My Trips and Trip Dashboard (including 2-digit hour timestamps).
- **Tablet (`1024×768`) modal flow:** `AddEditExpenseSheet` dialog renders cleanly with zero overflow.

### 4. Live Android Integration Test (`integration_test/app_test.dart`) — 1 passed
- **Target Device:** `emulator-5554` (`tripkhata_api35`, Android 15 / API 35 `arm64-v8a`)
- **Verified against real on-device SQLite (`AppDatabase.defaults()`):** Full profile setup → 3-day trip with 4 members → Day 1/Day 2 expenses (with edit, delete, undo) + Day 3 empty → Settle Up → Final Report → End Trip → offline PDF generation → JSON backup, wipe, restore, and read-only lock (`00:20 +1: All tests passed!`).

## Release APK Verification

- **Artifact:** `build/app/outputs/flutter-apk/app-release.apk`
- **Package ID:** `com.tripkhata.app` (`versionCode='3'`, `versionName='1.0.0'`)
- **Min / Target / Compile SDK:** `24` (`>= 23`; Flutter 3.50 template minimum is 24) / `36` / `36`
- **Permissions (`aapt2 dump permissions`):** Only `com.tripkhata.app.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` — **no `INTERNET` permission**.
- **Signature (`apksigner verify --print-certs`):** Verified (`APK Signature Scheme v2: true`, RSA 2048-bit, `CN=TripKhata, OU=Mobile, O=TripKhata, L=Ahmedabad, ST=Gujarat, C=IN`).
