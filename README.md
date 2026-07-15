# SpendLens

SpendLens is a privacy-first Flutter app that turns Indian bank-statement PDFs into understandable spending summaries without bank logins, cloud uploads, or LLMs.

## Planned first release

- On-device PDF text extraction and deterministic parsing
- RBI scheduled retail-bank detection
- Reconciliation and partial-parse diagnostics
- Editable categories and remembered merchant rules
- Category, daily-spend, and large-spend views
- Searchable transactions and saved statement history
- Adaptive Android/iOS layouts, light/dark themes, and accessible chart alternatives

## Development

Flutter is installed at `C:\Users\navg\flutter`.

```powershell
& "C:\Users\navg\flutter\bin\flutter.bat" pub get
& "C:\Users\navg\flutter\bin\flutter.bat" analyze
& "C:\Users\navg\flutter\bin\flutter.bat" test
& "C:\Users\navg\flutter\bin\flutter.bat" run
```

## Privacy boundary

Imported files and analyses stay on the device. SpendLens has no account system, analytics SDK, remote parser, or generative-AI dependency.

## Project context

- `PRODUCT.md` — product purpose and principles
- `DESIGN.md` — visual and interaction system
- `CHANGELOG.md` — shipped changes and implementation decisions

