---
name: play-listing
description: >-
  Use for Serbian Google Play listing work on Udahni: title, short description, full description, government attribution, store metadata sync, or Play Console verification. Covers the companion aso checker commands, the fastlane listing lane, and the required before/after verification steps.
---

# Play listing for Udahni

- Copy sources: `aso/sr.json` (package, locale, title, short_description) and
  `aso/sr-full-description.txt` (full description; the independence disclaimer
  sits in the first paragraph, every official source URL on its own line).
- Bundled attribution: `assets/government_sources.json` (`disclaimer` and
  `sources` with `label` and `url` each).
- Record the app commit before editing the copy and use it as `--base`.
- Draft checks from the companion `serbia-open-data-website` checkout:
  `./scripts/aso check udahni --app-dir <abs app path> --locale sr --base <pre-change commit> --fields <changed fields>`
  and `./scripts/aso check-sources udahni --app-dir <abs app path>`.
- Offline checks in this repo: `flutter test --no-pub test/government_disclosure_test.dart`;
  Android's `checkGovernmentDisclosure` runs before every debug/profile/release build.
- For an authorized upload, export `ASO_TOOL` as the absolute path to the companion checkout’s
  `scripts/aso` and run `bundle exec fastlane android listing`.
  The production lane runs the same checks and uploads the listing with the AAB.
- After authorized publication only:
  `./scripts/aso verify-live udahni --app-dir <abs app path> --locale sr --country RS --fields <fields>`.
  Pending review or unavailable readback stays unverified.
- `scripts/sync-play-metadata.sh` regenerates `fastlane/metadata/android/sr`
  from the aso sources; it runs automatically in both upload lanes.
- Full workflow: `docs/play_store.md` and `AGENTS.md`.
