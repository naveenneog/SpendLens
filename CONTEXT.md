# SpendLens Context

## Resume anchor

SpendLens is a privacy-first Flutter app in `C:\Users\navg\DailyApps\SpendLens`. It analyzes Indian bank-statement PDFs entirely on-device without bank credentials, cloud uploads, analytics, LLMs, or a remote parser.

Current version: `0.2.0+2`

Read these files before changing the product:

1. `PRODUCT.md`
2. `DESIGN.md`
3. `CHANGELOG.md`
4. This file

## Current status

- Flutter 3.44.4 / Dart 3.12.2
- Android and iOS targets generated
- Android debug APK builds and runs
- GitHub Pages source lives in `docs/` and performs zero-retention, in-browser PDF analysis
- Manual Android validation used an uncommitted local Axis PDF and reconciled exactly with its source statement. No statement file, account identifier, transaction description, or financial amount is stored in this repository.
- Automated suite: 40 parser, bank registry, categorization, SQLite, controller, privacy, concurrency, and widget tests
- Release APK: `artifacts\SpendLens-v0.2.0.apk`
- Release SHA-256: `674D360C19FFCE5CFE33BAD2CE0F313347D6725869046A2FBEE4780A4C3159CE`
- Published live: public repository, GitHub Pages analyzer, and the v0.2.0 APK release (URLs in the publish handoff below)

## Publish handoff — 18 July 2026

Everything from the restart handoff below is complete. SpendLens v0.2.0 is published.

Live links:

- Repository: <https://github.com/naveenneog/SpendLens>
- GitHub Pages analyzer: <https://naveenneog.github.io/SpendLens/>
- Release: <https://github.com/naveenneog/SpendLens/releases/tag/v0.2.0>

Completed after restart:

1. Reran `.\tool\emulator_smoke.ps1` against `emulator-5554`: passed end to end (onboarding, native picker, `Verified` import review, dashboard totals `₹26,200.00` spent / `₹98,800.00` closing, transactions, complete data deletion, and cleared-state relaunch). Screenshots saved under `build\emulator-smoke\`.
2. Reviewed screenshots; launcher/splash logo, privacy notice, and Indian-grouped totals confirmed.
3. `feature/github-pages` is merged into `main` (merge commit `2521cc4`).
4. Created the public repository, pushed `main`, enabled GitHub Pages from `/docs` (build status `built`), and created release `v0.2.0` with the APK attached. The uploaded APK SHA-256 matches the recorded checksum.
5. Verified live: Pages returns HTTP 200 with title "SpendLens — private statement analysis"; the release APK download returns HTTP 200 as `application/vnd.android.package-archive`.

Validation rerun on 18 July 2026:

```text
flutter test: 40 passed
flutter analyze: no issues
node tool/verify_web_privacy.mjs: passed
tool/emulator_smoke.ps1: passed (emulator-5554)
```

Next work is under "Next highest-value work" at the end of this file.

## Restart handoff — 17 July 2026

Current branch: `main` (`feature/github-pages` merged via `2521cc4`)

Completed and ready to commit:

- `docs/` is a responsive GitHub Pages analyzer with self-hosted PDF.js.
- Browser analysis uses no cookies, local/session storage, IndexedDB, service worker, analytics, external runtime assets, or authored network requests.
- CSP uses `connect-src 'none'`; users can clear rendered/model/byte data immediately; analysis auto-clears after 15 minutes of inactivity.
- Browser QA passed with synthetic data, the uncommitted local Axis PDF (83 transactions), encrypted PDF wrong/correct password flows, clear-DOM checks, zero browser storage, zero external requests, keyboard file selection, mobile layout, and 200% text reflow.
- Both Dart and browser parsers now preserve `DR`, leading-minus, and zero-crossing overdraft balances and validate declared total column order.
- The RBI registry now uses the current `Slice Small Finance Bank Limited` name with former North East Small Finance Bank aliases.
- APK dark-theme primary foreground and filled-button colors are separated for contrast.
- Fully synthetic plain/encrypted PDF fixtures and `tool/emulator_smoke.ps1` are present.
- Release build succeeded after these changes; the v0.2 APK and checksum are recorded above.

Validation completed immediately before restart:

```text
flutter test: 40 passed
flutter analyze: no issues
node tool/verify_web_privacy.mjs: passed
flutter build apk --release: passed
Playwright browser QA: passed, 0 page errors, 0 console errors, 0 external requests, 0 persistent storage
```

Remaining after restart (all resolved 18 July 2026 — see the publish handoff above):

1. Cold-boot or recreate the Android emulator, then rerun `.\tool\emulator_smoke.ps1`. Repeated DocumentsUI testing corrupted the emulator `/sdcard` FUSE mount, and `adb reboot` did not finish booting. Earlier smoke attempts successfully reached onboarding, native picker, verified import review, and the dashboard before emulator instability. (Done: the running `emulator-5554` completed the full smoke on the first attempt.)
2. Review screenshots under `build\emulator-smoke\` and confirm the launcher/splash logo. (Done.)
3. Commit and merge `feature/github-pages`. (Done: merged as `2521cc4`.)
4. Create public repo `github.com/naveenneog/SpendLens`, push `main`, enable GitHub Pages from `/docs`, upload `artifacts\SpendLens-v0.2.0.apk` to release `v0.2.0`, and verify the live URL. (Done.)
5. Update this file with the GitHub Pages/release URLs and final emulator result. (Done.)

Useful restart commands:

```powershell
Set-Location "C:\Users\navg\DailyApps\SpendLens"
git status
node tool\verify_web_privacy.mjs
& "C:\Users\navg\flutter\bin\flutter.bat" test
& "C:\Users\navg\flutter\bin\flutter.bat" analyze
& .\tool\emulator_smoke.ps1
```

## Architecture

### Application

- `lib/application/app_controller.dart`
  - Bootstrap and settings
  - Import state machine
  - Password retry
  - Save/delete/restore statements
  - Transaction category edits and remembered merchant rules

### Domain

- `lib/domain/models/`
  - Banks and status
  - Statements, warnings, reconciliation quality
  - Transactions and spend categories
  - App settings
- `lib/domain/services/transaction_categorizer.dart`
  - Explainable, deterministic keyword rules
  - Token-boundary matching
  - User merchant-rule override

Money is stored as integer paise, never floating-point values.

### Parsing

- `lib/data/banks/indian_bank_registry.dart`
  - 78 RBI scheduled retail banks
  - 12 public, 21 private, 11 small-finance, 6 payments, 28 RRBs
  - Source: `https://www.rbi.org.in/scripts/banklinks.aspx`
- `lib/data/banks/bank_detector.dart`
  - Official names, aliases, IFSC prefixes
- `lib/data/parsing/statement_text_parser.dart`
  - Common Indian date formats
  - Multiline description recovery
  - Amount/balance row extraction
  - Debit/credit inference from consecutive balances
  - Opening/closing equation
  - Declared transaction-total comparison
  - Explicit `Verified`, `Needs review`, or `Incomplete` result
- `lib/data/parsing/pdf_text_extractor.dart`
  - Dart interface and native method channel

### Native platform code

- Android: `android/app/src/main/kotlin/com/naveenneog/spend_lens/MainActivity.kt`
  - Android Storage Access Framework PDF picker
  - PDFBox-Android text extraction on a worker thread
- iOS: `ios/Runner/AppDelegate.swift`
  - `UIDocumentPickerViewController`
  - PDFKit text extraction on a worker queue
  - Temporary picker-copy deletion
  - SQLite directory backup exclusion

### Persistence

- `lib/data/storage/local_statement_repository.dart`
  - SQLite tables: `statements`, `merchant_rules`, `settings`
  - Analyses are JSON documents within SQLite for schema agility
  - Concurrent first access is serialized through one database-open future
  - Category-rule changes and full financial-data deletion are transactional
- `lib/data/storage/in_memory_statement_repository.dart`
  - Test implementation

### UI

- `lib/presentation/onboarding/`
- `lib/presentation/importing/`
- `lib/presentation/overview/`
- `lib/presentation/transactions/`
- `lib/presentation/statements/`
- `lib/presentation/settings/`
- `lib/presentation/shell/adaptive_shell.dart`

Compact Android uses a Material navigation bar; compact iOS uses a Cupertino tab bar. Expanded widths switch to a navigation rail and wider data layouts.

## Privacy invariants

Do not add:

- Bank credential collection
- Network upload of statements or extracted transactions
- Analytics or advertising SDKs
- Remote OCR or parsing
- LLM categorization
- Logging of statement text, account numbers, or transaction descriptions

PDF passwords are passed to the native extractor in memory and are never persisted.
Android backup/device transfer is disabled. The iOS database is excluded from backup. Imported iOS picker copies and in-memory PDF bytes are released as soon as they are no longer needed.

## Parser contract

The registry can identify all 78 listed banks, but this is not the same as claiming every bank PDF layout is fixture-verified. Unknown layouts use the deterministic generic parser. If balances or declared totals do not match, the UI must say **Needs review** and retain the warning details.

Never convert a parse error into a success-shaped empty dashboard.

## Known limitations

1. Image-only/scanned PDFs are rejected. Add on-device OCR as a separate feature.
2. Only representative Axis and HDFC-style text fixtures currently exist. Add sanitized fixtures whenever users provide a new bank layout.
3. iOS code cannot be compiled on Windows; validate it on macOS/Xcode before App Store distribution.
4. PDFBox cold extraction is slow on the Android x86 emulator; release builds and physical ARM devices should be profiled separately.
5. The RBI registry is hard-coded from the directory checked 15 July 2026. Add a CI drift check before long-term release maintenance.
6. The included Android APK is debug-key signed for direct/GitHub sideloading. Configure private release signing before Play Store distribution.

## Commands

```powershell
Set-Location "C:\Users\navg\DailyApps\SpendLens"
& "C:\Users\navg\flutter\bin\dart.bat" format lib test
& "C:\Users\navg\flutter\bin\flutter.bat" analyze
& "C:\Users\navg\flutter\bin\flutter.bat" test
& "C:\Users\navg\flutter\bin\flutter.bat" build apk --debug
& "C:\Users\navg\flutter\bin\flutter.bat" build apk --release
```

## Version-control structure

- `feature/foundation`
- `feature/parser-engine`
- `feature/local-storage`
- `feature/adaptive-ui`

Each feature is committed separately and merged into `main` with a merge commit.

## Next highest-value work

1. Add sanitized HDFC, ICICI, SBI, Kotak, SFB, payments-bank, and RRB PDF fixtures from real exports.
2. Add local OCR for image-only statements.
3. Add encrypted local backup/export.
4. Add monthly multi-statement comparison and duplicate import detection.
5. Validate and ship the iOS build from macOS/Xcode.
