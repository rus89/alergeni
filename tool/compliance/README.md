# Vendored: mjmirza/app-store-compliance

Pre-submission guard for Google Play and App Store rejections, vendored for
release-tag automation.

- Source: https://github.com/mjmirza/app-store-compliance
- Pinned commit: `d48a5e16b556d0f8b6cc41bca851fb9d1579c978`
- License: OpenRoots Agent License 2.3 (see `LICENSE`)

Contents (upstream layout preserved so the guard finds its rule pack):

- `agent-os/hooks/app-store-compliance-guard.sh` — the standalone guard
- `data/` — rule packs (rejection patterns, regulatory deadlines, detection recipes, ruling register)
- `scripts/validate-privacy-manifest.py` — Apple privacy manifest validator used by the guard
- `VERSION` — upstream rule pack version

Run the guard and its wrapper regression checks from the app root:

```bash
python3 test/compliance-guard-test.py
./scripts/run-compliance-guard.sh
```

The wrapper requires Git and Python 3. It snapshots current tracked files and
nonignored new files from this worktree, preserving unstaged edits and deletions.
A later ignore rule does not hide tracked source. It excludes the root `tool/`,
`build/`, `.worktrees/`, `.dsh/` and `.dart_tool/` directories, `.env`/`.env.*`
files, `android/key.properties`, keystores (`.jks`/`.keystore`), and symlinks.
Keep all other local credentials ignored. The real index and worktree are unchanged;
the temporary copy is removed on exit. Vendored rules are copied separately so
they cannot trigger findings against themselves.

Exit codes: `0` no critical blockers, `1` nothing was checked, `2` BLOCKED on
critical rejection risks. Lower-severity advisories can remain when the command
exits `0`; inspect its output. The vendored guard supports local environment
overrides including `APP_STORE_GUARD_OK=1`; release CI sets no override and runs
the guard as a required step on every `v*` tag. Do not use an override as release
verification. The workflow also runs the wrapper regression tests.

## iOS required-reason manifest review (2026-12-02)

`ios/Runner/PrivacyInfo.xcprivacy` is a Runner resource, so Xcode copies it to the
app bundle root. `CA92.1` covers app-local SharedPreferences choices and state.
The nearest-station action computes distance to public stations on-device; it
saves the selected station ID, not the device coordinates. `C617.1` covers the
app-container file metadata used by flutter_map 8.2.2's native tile-cache eviction.

The inspected Flutter engine ships file-timestamp and boot-time declarations.
shared_preferences_foundation 2.5.6 ships `1C8F.1`; this app adds `CA92.1` for
its app-only use. The resolved geolocator_apple, in_app_review, package_info_plus and url_launcher_ios packages
also contain manifests. path_provider_foundation 2.6.0 uses Dart/FFI.
Before iOS submission, inspect the final bundle and Xcode privacy report;
source checks cannot prove SDK manifests are included in the archive.

The app code has no advertising, account or analytics SDK, so the manifest sets
tracking to false. **This is a required-reason declaration, not a completed App
Store collection assessment.** It deliberately does not assert an empty
`NSPrivacyCollectedDataTypes` list: public-data and OpenStreetMap tile requests
send network metadata to providers, and their retention/use must be established
before declaring collection types, purposes and identity linkage. The guard's
nutrition-label advisory remains actionable. Complete the provider review and
App Store Connect privacy details before submitting to Apple.

Apple references: [required-reason API categories and reasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype),
[manifest keys and target resources](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files),
[data collection entries (TN3184)](https://developer.apple.com/documentation/technotes/tn3184-adding-data-collection-details-to-your-privacy-manifest),
and [collection definition and on-device processing](https://developer.apple.com/app-store/app-privacy-details/).
