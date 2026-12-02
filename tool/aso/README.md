# Vendored: facundoolano/aso

App Store Optimization toolkit for iTunes and Google Play, vendored as a
reference tool for optional keyword and visibility scoring.

- Source: https://github.com/facundoolano/aso
- Pinned commit: `ece0625e2ed83d4f139623c2b64c6e2f8a8d343f`
- Version: `1.1.2` (unmaintained since 2023 — reference only, not a dependency of the app)
- License: ISC (see `LICENSE`)

Usage: `scripts/aso-score.sh` from the repo root. Use Node.js 22.12 or later. Run
`npm install --omit=dev` here on first use and after changing the scraper version. It queries Google Play for the
app's package (`aso/sr.json`), so throttling may apply; it is intentionally
not part of CI.

The local Google Play adapter uses scraper 10.1.4 for the current listing format.
It treats Play’s explicit null autocomplete list as empty and propagates other request or parsing failures. Run `npm test` here to exercise the adapter offline.
