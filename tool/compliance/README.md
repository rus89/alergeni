# Vendored: mjmirza/app-store-compliance

Pre-submission guard for Google Play and App Store rejections, vendored for
release-tag automation.

- Source: https://github.com/mjmirza/app-store-compliance
- Pinned commit: `d48a5e16b556d0f8b6cc41bca851fb9d1579c978`
- License: OpenRoots Agent License 2.3 (see `LICENSE`)

Contents:

- `app-store-compliance-guard.sh` — the standalone guard (run `bash tool/compliance/app-store-compliance-guard.sh .` from the repo root)
- `data/` — rule packs (rejection patterns, regulatory deadlines, detection recipes, ruling register)
- `scripts/validate-privacy-manifest.py` — Apple privacy manifest validator used by the guard

Exit codes: `0` CLEAR, `1` nothing was checked, `2` BLOCKED on critical
rejection risks. Environment overrides: `APP_STORE_GUARD_OK=1` (allow despite
critical findings), `APP_STORE_GUARD_BLOCK_UNCHECKED=1`, `APP_STORE_GUARD_REQUIRE_READINESS=1`,
`APP_STORE_GUARD_SLOW_SECS`, `APP_STORE_GUARD_STALE_DAYS`.

The release-tag workflow (`.github/workflows/release.yml`) runs the guard on
every `v*` tag; a BLOCKED verdict fails the run.

Known finding at vendoring time: `FLUTTER-PRIVACY-MANIFEST-MISSING`
(iOS-only; an app-level `PrivacyInfo.xcprivacy` is not present).
