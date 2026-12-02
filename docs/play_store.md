# Android Google Play Store — release checklist

Use this when preparing an app update for the Play Store.

## Version

- Version is defined in `pubspec.yaml`: `version: 1.0.0+1` (versionName `1.0.0`, versionCode `1`). Bump before each store update (e.g. `1.0.1+2`).
- Android reads versionCode and versionName from Flutter; no separate edit in `build.gradle.kts` is needed.

Commit the version bump with the Serbian release notes at `fastlane/metadata/android/sr/changelogs/<versionCode>.txt`. From the project root, set `release_version` to the intended version and replace `HEAD` with the release commit if needed. The check reads both files from the same commit that receives the tag.

```bash
release_version=1.2.3+8
release_commit=$(git rev-parse --verify 'HEAD^{commit}') &&
  ruby scripts/check-release.rb "$release_version" "$release_commit" &&
  git tag "v$release_version" "$release_commit"
```

## Signing

- `android/key.properties` contains `keyAlias` and `storeFile` (no passwords). File is gitignored.
- Upload-keystore password lives in macOS Keychain under service `udahni-upload-keystore`, account `$USER`. Store it once with:
  ```bash
  security add-generic-password -a "$USER" -s "udahni-upload-keystore" -w <password> -U
  ```
- `build.gradle.kts` reads `RELEASE_STORE_PASSWORD` and `RELEASE_KEY_PASSWORD` from the environment first, falling back to `key.properties` values if set. `scripts/build-release.sh` is the supported entry point — it pulls the password from Keychain and exports those env vars.
- Android release builds require a keystore file, key alias, and both passwords. Debug and profile builds can run without the upload keystore.
- Create an upload keystore if needed: [Flutter signing docs](https://docs.flutter.dev/deployment/android#signing-the-app).
- App is enrolled in Google Play App Signing — if the upload key is ever compromised, request a reset via Play Console.

## Build

From project root:

```bash
./scripts/build-release.sh
```

The signed build runs a Git branch audit before reading signing credentials. It
reports merged and inactive branches using local history and needs Python 3.9+
for the audit. Build and upload can continue if the audit reports a finding or
cannot run.

This runs `flutter build appbundle --release --obfuscate --split-debug-info=build/debug-info/` and writes `build/app/outputs/bundle/release/app-release.aab`. Keep `build/debug-info/` locally for crash symbolication (gitignored under `/build/`).

Run `./scripts/check-android.sh` to verify the disclosure task and upload-signing guard locally. It uses Flutter, the Android SDK, Git, and `jq` to run Gradle prebuild checks in a temporary copy of your current files without upload signing credentials.

## Publish from the CLI

Use a supported Ruby and install the locked dependencies. With Homebrew Ruby 3.4, run from the project root:

```bash
export PATH="$(brew --prefix ruby@3.4)/bin:$PATH"
bundle install
```

The `fastlane-publisher` service account in `udahni-play-publishing` has app-level Production access for Udahni. On the configured Mac, set `GOOGLE_APPLICATION_CREDENTIALS` to the isolated Cloud CLI profile. Fastlane uses the service account's short-lived tokens. [Google Play API setup](https://developers.google.com/android-publisher/getting_started)

```bash
export GOOGLE_APPLICATION_CREDENTIALS="$HOME/.config/gcloud-udahni/application_default_credentials.json"
bundle exec fastlane android production_status
```

After the release checks pass and the intended release tag exists, check out that exact tagged commit. Use the Production lane with an explicit version to build, sign, and submit the update for a full rollout:

```bash
bundle exec fastlane android production version:1.2.3+8
```

The lane requires `refs/tags/v1.2.3+8` to resolve to the current checkout, with the matching committed version and nonempty Serbian changelog. Tracked changes and nonignored untracked files stop the lane before building. Ignored signing configuration and build outputs are allowed. The lane records the starting commit and checks the tag, checkout, and clean source again after the build, before uploading to Play. If either verification fails, the lane stops.

Use `production_status` to follow the release through Google Play review and publication.

## Release config (already set)

- `compileSdk` is 36 (required by some plugins; backward compatible).
- `targetSdk` is 36 to meet [Google Play target API requirements](https://developer.android.com/google/play/requirements/target-sdk).
- `minSdk` follows Flutter default (21).

## Store listing (Play Console)

The expected Serbian title and short description live in `aso/sr.json`. Keep
these fields aligned with the approved copy for the task. Use the shared checker
from the companion `serbia-open-data-website` checkout. Replace `REF` with the
app repository commit recorded before editing the listing.

```sh
./scripts/aso check udahni --locale sr --base REF --fields title
./scripts/aso verify-live udahni --locale sr --country RS
```

For a title-only task, `check` validates the copy and rejects changes to the
short description. Include each approved field in `--fields` when the task also
changes it. Review the exact before/after diff. A draft task finishes after this
check passes and the copy is reviewed. A publishing task finishes after
`verify-live` confirms the approved fields on the live Serbian storefront.
Pending review, mismatches, and unavailable observations require follow-up.

Record the pre-change date, Serbian listing visitors by traffic source, and
first-time acquisitions from Play Console before publishing. Download growth
requires a later comparison over a defined period with seasonality considered.

Submit listing changes in Play Console, or publish them from the CLI. The
production Fastlane lane uploads the app bundle together with the Serbian
listing metadata, available store artwork, and the screenshots that
`scripts/sync-play-metadata.sh` synced from `aso/` and
`assets/screenshots/store/`. Both upload lanes are gated on the companion
checker, so export `ASO_TOOL` to the companion `serbia-open-data-website`
checkout's `scripts/aso` before running them; the metadata-only `listing`
lane selects an active production version and uploads listing text and images. It skips bundles and release notes. Feature graphic, content rating,
privacy policy URL, and target audience are maintained in Console. The app
icon is included in the app as `@mipmap/launcher_icon`.

## Before uploading

- Run `flutter analyze` and `flutter test`.
- Check the release guards with `bash test/check-release-test.sh` and `bundle exec ruby test/production-lane-test.rb`. The Fastlane test uses temporary Git repositories and replaces signing and upload actions.
- Install and test a release build locally: `flutter run --release` or install the AAB on a device via internal testing.

## Release-tag automation

Pushing a `v*` tag runs `.github/workflows/release.yml`: Flutter analyze, the
full test suite (which includes the government disclosure test), and the App
Store Compliance Guard vendored at `tool/compliance/`. A BLOCKED verdict fails
the run. Fix critical findings before submitting. Run
`python3 test/compliance-guard-test.py` after changing the wrapper. The guard
scans current tracked source and nonignored new files, including local edits;
it excludes generated output, vendored tools and signing inputs. A passing
static scan does not certify App Store privacy labels; see
`tool/compliance/README.md` for the manifest review scope.

`tool/aso/` holds the vendored
`facundoolano/aso` library for optional visibility scoring via
`scripts/aso-score.sh` (network tool, not in CI).

## Government attribution and full-description checks

`assets/government_sources.json` is the bundled source of truth for the exact
independence disclaimer and official dataset links rendered in About. Keep it
registered in `pubspec.yaml`. Preserve the JSON shape (`disclaimer`, `sources`,
with `label` and `url` for each source). The Serbian full listing is tracked at
`aso/sr-full-description.txt`: put the exact disclaimer in its first paragraph
with the disclaimer sentence on its own line, and each source URL on its own
line, with the government publisher identified.

From a standalone app clone, `flutter analyze --no-pub` and `flutter test --no-pub`
verify the code, bundled asset and reachable About UI offline after `flutter pub get`.
Run `flutter test --no-pub test/government_disclosure_test.dart` for the focused
reachable-UI check; expected official source URLs are pinned independently of
the asset. These checks need neither the companion checkout nor live source requests.
Android's `checkGovernmentDisclosure` Gradle task runs the listing and focused
reachable-UI tests before `preBuild`. It applies to debug, profile, and release
builds (APK and app bundle). These checks run offline after dependencies and the
Flutter/Android toolchains are installed; source availability and Play readback
are separate checks. A standalone clone needs no companion checkout to build.

For the shared source/listing checker, use the companion website checkout:

```sh
./scripts/aso check udahni --app-dir /path/to/reviewed/app --locale sr --base REF --fields full_description
./scripts/aso check-sources udahni --app-dir /path/to/reviewed/app
./scripts/aso verify-live udahni --app-dir /path/to/reviewed/app --locale sr --country RS --fields full_description
```

Record the app commit before editing and use it for `REF`. Run the draft check
and `check-sources` before marking a source/disclaimer draft ready. Review the
exact copy and verify that each official dataset matches the app's actual data.
Publication is a separate action requiring an explicit publication request;
passing offline checks does not publish a listing or confirm the live store.
After authorized publication, the full-description live check must confirm the
reviewed copy. Pending review or unavailable readback stays unverified.
