# SpendLens engineering instructions

Read `PRODUCT.md`, `DESIGN.md`, and `CONTEXT.md` before making changes.

- Keep all statement processing and persistence on-device.
- Do not add bank-login flows, analytics, cloud uploads, remote OCR, LLM calls, or transaction logging.
- Store money as integer paise.
- Preserve explicit parse confidence, balance reconciliation, and review warnings.
- Add sanitized parser fixtures for every newly supported statement layout.
- Follow adaptive Android/iOS controls, safe areas, scalable text, reduced motion, and color-independent chart labeling.
- Run `flutter test` and `flutter analyze` for every code change.
- Run `node tool/verify_web_privacy.mjs` for every GitHub Pages change.
- Never add browser storage, analytics, external runtime assets, or authored network requests under `docs/`.
- Maintain `CHANGELOG.md` with successful approaches and failed approaches that materially affect future work.
