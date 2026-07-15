# SpendLens Context

## Resume anchor

SpendLens is a privacy-first Flutter app in `C:\Users\navg\DailyApps\SpendLens`. It analyzes Indian bank-statement PDFs entirely on-device without bank credentials, cloud uploads, analytics, LLMs, or a remote parser.

Current version: `0.1.0+1`

Read these files before changing the product:

1. `PRODUCT.md`
2. `DESIGN.md`
3. `CHANGELOG.md`
4. This file

## Current status

- Flutter 3.44.4 / Dart 3.12.2
- Android and iOS targets generated
- Android debug APK builds and runs
- Manual Android validation used an uncommitted local Axis PDF and reconciled exactly with its source statement. No statement file, account identifier, transaction description, or financial amount is stored in this repository.
- Automated suite: 35 parser, bank registry, categorization, SQLite, controller, privacy, concurrency, and widget tests
- Release APK: `artifacts\SpendLens-v0.1.0.apk`
- Release SHA-256: `766590E5794ACE9C290C1B9586EECD34A4C22B5D9BB7ECDA7A8D676ADF8B67AC`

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
