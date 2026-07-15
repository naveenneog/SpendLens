# Changelog

All notable changes and implementation decisions are recorded here.

## Unreleased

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

### Decisions

- Statements are processed locally without bank credentials, cloud uploads, or LLMs.
- The RBI scheduled retail-bank registry covers public, private, small-finance, payments, and regional-rural banks.
- Parsers must expose confidence and reconciliation diagnostics rather than silently accepting uncertain data.
- Paytm Payments Bank remains in the detector for historical statements but is flagged as licence-revoked effective 24 April 2026.
- Native PDFKit/PDFBox extraction avoids a commercial PDF SDK while keeping statement content offline.
