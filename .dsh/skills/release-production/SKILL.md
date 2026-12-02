---
name: release-production
description: Use when preparing or running a Udahni Play release: version bump, Serbian changelog, release tag, the fastlane production lane, or following a release through Play review. Covers the exact commands, the release-tag CI checks, and post-release verification.
---

# Releasing Udahni to Google Play Production

1. Bump `version:` in `pubspec.yaml` and commit the matching Serbian changelog
   at `fastlane/metadata/android/sr/changelogs/<versionCode>.txt` with it.
2. Verify and tag from the release commit:
   `release_version=<v> ruby scripts/check-release.rb "$release_version" "$(git rev-parse HEAD)"`
   then `git tag "v$release_version"`.
3. On the tagged commit:
   `export GOOGLE_APPLICATION_CREDENTIALS="$HOME/.config/gcloud-udahni/application_default_credentials.json"`
   and
   `ASO_TOOL=<companion scripts/aso> bundle exec fastlane android production version:<v>`.
4. `bundle exec fastlane android production_status` follows the release through
   Play review and rollout.
5. CI on `v*` tags runs flutter analyze, flutter test, and the App Store
   Compliance Guard (`tool/compliance/app-store-compliance-guard.sh`). Fix a
   BLOCKED verdict before the store submission; `APP_STORE_GUARD_OK=1` is a
   deliberate local override only.
6. `docs/play_store.md` holds the full checklist (signing, Keychain, build, upload).
