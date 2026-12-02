# Vendored: facundoolano/aso

App Store Optimization toolkit for iTunes and Google Play, vendored as a
reference tool for optional keyword and visibility scoring.

- Source: https://github.com/facundoolano/aso
- Pinned commit: `ece0625e2ed83d4f139623c2b64c6e2f8a8d343f`
- Version: `1.1.2` (unmaintained since 2023 — reference only, not a dependency of the app)
- License: ISC (see `LICENSE`)

Usage: `scripts/aso-score.sh` from the repo root. First run needs Node.js and
a one-time `npm install` inside this directory. It queries Google Play for the
app's package (`aso/sr.json`), so throttling may apply; it is intentionally
not part of CI.
