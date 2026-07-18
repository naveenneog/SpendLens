# Changelog

All notable changes and implementation decisions are recorded here.

## 0.2.0 published - 2026-07-18

### Released

- Reran the Android emulator smoke on `emulator-5554`: passed end to end (onboarding, native picker, `Verified` reconciliation, dashboard totals `₹26,200.00` spent / `₹98,800.00` closing, transactions, complete data deletion, and cleared-state relaunch).
- Reconfirmed `flutter test` (40 passed), `flutter analyze` (no issues), and `node tool/verify_web_privacy.mjs` (passed) on the published tree.
- Created the public repository `github.com/naveenneog/SpendLens` and pushed `main`.
- Enabled GitHub Pages from `/docs`; the zero-retention browser analyzer is live at <https://naveenneog.github.io/SpendLens/>.
- Published release `v0.2.0` with `SpendLens-v0.2.0.apk`; the uploaded APK SHA-256 matches the recorded `674D360C19FFCE5CFE33BAD2CE0F313347D6725869046A2FBEE4780A4C3159CE`.
- Verified the live Pages URL (HTTP 200, title "SpendLens — private statement analysis") and the release APK download (HTTP 200, `application/vnd.android.package-archive`).

### Notes

- A full git-history secret scan found no real credentials — only the intentional synthetic fixture passwords in `tool/generate_synthetic_statements.py`.
- `artifacts/` is gitignored, so the APK ships via the GitHub release rather than the repository tree. The two synthetic PDF fixtures remain the only tracked binaries.

## 0.2.0 - 2026-07-17

### Added

- Defined the privacy-first product contract for an adaptive Android and iOS app.
- Established the visual system, accessibility baseline, and native interaction rules.
- Scaffolded the Flutter project.
- Added the 78-bank RBI scheduled retail registry: 12 public-sector, 21 private-sector, 11 small-finance, 6 payments, and 28 regional-rural banks.
- Added deterministic bank detection using official names, aliases, and IFSC prefixes.
- Added a generic balance-sequence parser that handles multiline descriptions, common Indian date formats, debit/credit inference, reconciliation, and explicit review warnings.
- Added offline native PDF text extraction using PDFBox-Android and Apple PDFKit, including password and image-only PDF handling.
- Added explainable keyword categorization with user merchant-rule overrides.
- Added parser, categorization, and bank-registry regression tests.
- Added local SQLite persistence for statements, edited transactions, merchant rules, onboarding, theme, and large-spend preferences.
- Added in-memory and SQLite repository implementations with round-trip regression coverage.
- Added privacy onboarding, native PDF import, password handling, reconciliation review, responsive dashboard, daily and category charts, large-spend analysis, searchable transactions, editable categories, history, settings, and local data deletion.
- Added adaptive phone/tablet navigation with Android navigation bars/rails and an iOS tab-bar path.
- Added color-vision-safe category colors, screen-reader summaries, scalable text, reduced-motion handling, and light/dark themes.
- Added native Android and iOS document pickers to avoid broad storage permissions and plugin compatibility risk.
- Added a custom SpendLens launcher icon and native splash screens.
- Added controller and widget coverage for onboarding, import, review, persistence, navigation, password retry, and category edits.
- Disabled Android backup and device transfer for financial data, and excluded the iOS database from backups.
- Added iOS temporary-document cleanup after each imported PDF is read.
- Added atomic SQLite transactions for category-rule updates and complete financial-data deletion.
- Added sanitized internal error reporting so malformed local data cannot print transaction content.
- Added bounded Android PDF reads to enforce the 25 MB limit before memory allocation.
- Added Android R8 rules required for release builds with PDFBox.
- Added a responsive zero-retention GitHub Pages analyzer under `docs/`.
- Self-hosted PDF.js and locked authored browser connections with CSP `connect-src 'none'`.
- Added browser PDF drag/drop, password handling, explicit clearing, inactivity clearing, editable in-memory categories, charts, filters, and mobile transaction reflow.
- Added a generated 78-bank web registry sourced from the Dart registry.
- Added fully synthetic plain and password-protected PDF fixtures.
- Added a repeatable Android emulator smoke harness.
- Added static web privacy verification and browser QA for real/local PDFs, encrypted PDFs, clearing, keyboard access, mobile layouts, and 200% text reflow.

### Decisions

- Statements are processed locally without bank credentials, cloud uploads, or LLMs.
- The RBI scheduled retail-bank registry covers public, private, small-finance, payments, and regional-rural banks.
- Parsers must expose confidence and reconciliation diagnostics rather than silently accepting uncertain data.
- Paytm Payments Bank remains in the detector for historical statements but is flagged as licence-revoked effective 24 April 2026.
- Native PDFKit/PDFBox extraction avoids a commercial PDF SDK while keeping statement content offline.
- The app uses a custom native document picker because `file_picker` 11.0.2 did not compile with Flutter 3.44 / AGP 9 built-in Kotlin.
- Version 0.1 accepts text-based PDFs; image-only scans are rejected explicitly until on-device OCR is added.
- Category rules use token boundaries so names such as “Zuber” do not falsely match transport brand “Uber”.
- iOS 14 is the minimum target because the native PDF document-picker API is iOS 14+.
- Android release artifacts intentionally use the user's debug-key sideload workflow; Play Store distribution requires a private release keystore.

### Fixed

- Serialized concurrent first access to SQLite so app startup cannot race multiple database opens.
- Reconciled extracted totals against both the balance equation and a declared transaction-total line when present.
- Masked full account numbers to the final four digits.
- Prevented failed concurrent deletes from restoring unrelated statements.
- Released in-memory PDF bytes immediately after successful parsing or non-password failures.
- Corrected generated iOS asset-catalog build settings after launcher-icon generation.
- Invalidated stale delete undo actions before and after complete data deletion.
- Replaced early parser fixtures with fully synthetic accounts, payees, references, and amounts.
- Serialized financial writes so complete data deletion always wins over in-flight imports, category edits, deletes, and undo actions.
- Preserved `DR`, leading-minus, and zero-crossing overdraft balances in both APK and web parsers.
- Validated declared debit/credit totals using the detected statement column order.
- Updated North East Small Finance Bank detection to the current Slice Small Finance Bank name while retaining former-name aliases.
- Split dark-theme interactive foreground and filled-action colors to preserve contrast.
