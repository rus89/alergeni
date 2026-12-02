---
name: release-production
description: >-
  Use when preparing or running a Udahni Play release: version bump, Serbian changelog, release tag, the fastlane production lane, or following a release through Play review. Covers the exact commands, the release-tag CI checks, and post-release verification.
---

# Releasing Udahni to Google Play Production

1. Bump `version:` in `pubspec.yaml` and commit the matching Serbian changelog
   at `fastlane/metadata/android/sr/changelogs/<versionCode>.txt` with it.
2. Set the intended release version (replace the example below). Verify the commit before tagging it.

   ```bash
   release_version=1.2.3+8
   release_commit=$(git rev-parse --verify 'HEAD^{commit}') &&
     ruby scripts/check-release.rb "$release_version" "$release_commit" &&
     git tag "v$release_version" "$release_commit"
   ```

3. On the tagged commit:
   `export GOOGLE_APPLICATION_CREDENTIALS="$HOME/.config/gcloud-udahni/application_default_credentials.json"`
   Set `ASO_TOOL` to the absolute path to the companion checkout’s `scripts/aso`.
   For an authorized submission, run `bundle exec fastlane android production version:"$release_version"` with `ASO_TOOL` exported.
4. `bundle exec fastlane android production_status` follows the release through
   Play review and rollout.
5. CI on `v*` tags runs flutter analyze, flutter test, and the App Store
   Compliance Guard (`scripts/run-compliance-guard.sh`). Fix a
   BLOCKED verdict before submission.
6. `docs/play_store.md` holds the full checklist (signing, Keychain, build, upload).
