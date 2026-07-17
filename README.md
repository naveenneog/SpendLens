# SpendLens

SpendLens is a privacy-first Flutter app that turns Indian bank-statement PDFs into understandable spending summaries without bank logins, cloud uploads, or LLMs.

## Version 0.2

- On-device PDF text extraction and deterministic parsing
- Detection registry for 78 RBI scheduled retail banks
- Reconciliation and partial-parse diagnostics
- Editable categories and remembered merchant rules
- Category, daily-spend, and large-spend views
- Searchable transactions and saved statement history
- Adaptive Android/iOS layouts, light/dark themes, and accessible chart alternatives
- Native Android and iOS document pickers with no broad storage permission
- Password-protected PDF handling
- Local SQLite persistence and complete data deletion
- Zero-retention GitHub Pages analyzer in `docs/`
- Self-hosted PDF.js with a CSP that forbids authored network connections
- Explicit browser-memory clear and 15-minute inactivity clearing

## Development

Flutter is installed at `C:\Users\navg\flutter`.

```powershell
& "C:\Users\navg\flutter\bin\flutter.bat" pub get
& "C:\Users\navg\flutter\bin\flutter.bat" analyze
& "C:\Users\navg\flutter\bin\flutter.bat" test
& "C:\Users\navg\flutter\bin\flutter.bat" run
```

The current sideload artifact is:

`artifacts\SpendLens-v0.2.0.apk`

It follows the user's established debug-key signing workflow for direct/GitHub distribution. Configure a private release keystore before Play Store submission.

## Privacy boundary

Imported files and analyses stay on the device. SpendLens has no account system, analytics SDK, remote parser, or generative-AI dependency. Android backup/device transfer is disabled, the iOS database is excluded from backup, and temporary iOS document-picker copies are deleted after reading.

The GitHub Pages version holds the selected PDF and analysis only in the active browser tab. It uses no cookies, local storage, session storage, IndexedDB, service worker, analytics, or upload endpoint. Users can clear all rendered and in-memory statement data immediately.

## Web development

```powershell
& "C:\Users\navg\flutter\bin\dart.bat" run tool\export_web_bank_registry.dart
node tool\verify_web_privacy.mjs
python -m http.server 8765 --directory docs
```

The browser build vendors PDF.js under its Apache-2.0 license in `docs/vendor/`.

## Emulator smoke

```powershell
& .\tool\emulator_smoke.ps1
```

The smoke flow resets the app, imports a fully synthetic PDF through Android’s native document picker, verifies reconciliation and charts, navigates the main surfaces, clears all financial data, and confirms the cleared state survives relaunch.

## Bank coverage

The registry follows the [RBI Bank Links directory](https://www.rbi.org.in/scripts/banklinks.aspx):

- 12 public-sector banks
- 21 private-sector banks
- 11 small-finance banks
- 6 payments banks
- 28 regional-rural banks

Every registered bank can be detected by official name and known aliases; major IFSC prefixes improve detection. Statement layouts still vary, so the parser verifies the balance sequence and marks uncertain imports as **Needs review** rather than claiming unsupported certainty. Paytm Payments Bank is retained only to identify historical statements and is marked licence-revoked effective 24 April 2026.

## Current limitations

- Version 0.2 supports text-based PDFs. Image-only scans require a future on-device OCR module.
- The generic balance-sequence parser handles common Indian statement layouts, but every layout from all 78 banks cannot be fixture-verified without representative statements.
- iOS native code is included, but an iOS archive must be built and exercised on macOS/Xcode.
- The included Android APK is intended for sideload/GitHub distribution, not Play Store submission.

## Project context

- `PRODUCT.md` — product purpose and principles
- `DESIGN.md` — visual and interaction system
- `CHANGELOG.md` — shipped changes and implementation decisions
- `CONTEXT.md` — architecture, validation, limitations, and resume notes
