# Udahni

## Working with Milan

- Lead with the result or next action. Limit lists to five items, number multi-step work, and report progress during longer tasks. Use concrete time estimates when needed. Distinguish what you verified from what remains uncertain.
- Carry clear requests through their necessary follow-ups. Resolve routine, reversible choices yourself. Ask one focused question when the answer changes the outcome. Discuss major rewrites, breaking changes and new dependencies first. Confirm destructive actions.
- Inspect the branch, worktree and staged changes before editing. Preserve existing work and keep task changes on a task branch. Follow local conventions, investigate the cause of bugs, and make the smallest effective change.
- Run the applicable checks and report what passed. Commit the task changes, run Git hooks normally, merge through the repository’s usual process and verify the result on freshly fetched `origin/main`.
- Ask delegated agents to read this repository’s `AGENTS.md`. Reuse the existing harness. Superpowers and ECC are opt-in references. Ask Milan before adding hooks, MCP servers or installers.

## Git hooks

From the app root, run `flutter pub get` and enable the tracked hook once per clone with `git config --local core.hooksPath .githooks`. If you already use a custom hooks directory, integrate [.githooks/pre-commit](.githooks/pre-commit) with it before switching. Run `git hook run pre-commit` to verify setup.

Every commit checks staged Dart formatting without changing the index or working files, then runs `flutter analyze --no-pub` and `flutter test --no-pub` on the working tree. Run `flutter pub get` again after dependency changes. Claude’s project hooks use Node.js and jq. They check Git hook setup at startup, format edited Dart files, and run an individual matching unit or widget test when present. Submitting a prompt starts no Flutter commands. Keep machine-specific Claude hooks and permissions in `.claude/settings.local.json`. Run `./scripts/test-hooks.sh` when changing hook behavior.

## Dart and Flutter MCP

Use the project’s `dart` MCP server in a trusted checkout. Put the Dart executable from your Flutter SDK on the agent’s PATH and open a new agent session after checkout. To inspect a running debug app, use `flutter --print-dtd run -d <device-id>` or `flutter --print-dtd attach -d <device-id> --app-id <package-id>`. Connect MCP to the Dart Tooling Daemon URI printed by Flutter. Use the MCP tools for live widget trees and runtime errors.

## Agent skills

- After each app change, follow [Android emulator review](.agents/skills/android-emulator-review/SKILL.md) to rebuild, open the changed screen on a visible emulator, verify it is in the foreground and leave it running for Milan. Use a separate emulator per changed app when available.
- When reviewing supplied findings, use [Review findings](.agents/skills/review-findings/SKILL.md) to check each claim against the code and report the evidence.

## App and commands

Udahni (`com.serbiaOpenData.udahni`) is the Serbian pollen and allergen tracker for Android and iOS. Use `flutter pub get` to set up and `flutter run` to launch it. Run `flutter analyze` and `flutter test` before committing. Use `dart format` for changed Dart files. See [the release checklist](docs/play_store.md) for signing and store builds.

## Project development conventions

- Start features and bug fixes with a failing test, implement the smallest passing change, then refactor with tests green. Exercise real behavior and capture expected error output in tests. Keep failing tests in place while investigating them.
- Use domain names and the surrounding code style. Begin handwritten code files with two `ABOUTME:` comment lines explaining their purpose. Preserve accurate comments and use the formatter for whitespace changes. Get Milan’s approval before adding backward-compatibility behavior.
- Read [JOURNAL.md](JOURNAL.md) for relevant decisions at the start of work. Append durable findings and their rationale. Use the agent’s task list to track open work and confirm with Milan before dropping a task.

## Task start and close

1. Run `scripts/git-check.sh start` before editing. Check the branch, worktree,
   staged files, and commits listed against the local `origin/main`.
2. Before integrating, run `git fetch --no-tags origin main` and repeat the start
   check from the task branch. Review every `=` entry. Git found an equivalent
   patch on the `origin/main` side of the divergence.
3. After merging and publishing to `main`, run `scripts/git-check.sh finish <commit-id>`
   with the task commit ID or the resulting squash or rebase commit ID. Close the
   task only after the check confirms the commit on freshly fetched `origin/main`.

## Architecture

MVVM with Provider. Code under `lib/` is organized as follows.

- `core/` — config, constants, `AppError` sealed class, helpers, theme
- `core/services/` — `OnboardingService` (tracks first-run onboarding state via SharedPreferences)
- `data/` — `PollenApiService` (retry/backoff), `PollenRepository` (in-memory cache)
- `presentation/` — ViewModels (`ChangeNotifier`), screens and widgets

Data flow: REST API → `PollenApiService` → `PollenRepository` → ViewModels → Screens/Widgets

No domain/use-case layer. ViewModels call the repository directly.

## API Gotchas

- HTTP only (no TLS) — server at `77.46.150.200` doesn't support HTTPS; Android has a `network_security_config` exception for this host
- Two distinct base paths: `/api/opendata/*` for most data, `/api/site/{id}/` for weekly summaries
- Batch concentration fetching uses a 3-strategy fallback: `id__in=` → repeated `id=` params → chunked individual fetches (groups of 6)
- Historical data fallback: if today has no data, tries 1 year ago, then 2 years ago
- Off-season: October–January. Auto-detected, shows dialog
- Persistence: `PersonalAllergenViewModel` and `HomeViewModel` call `SharedPreferences.getInstance()` directly — not via `OnboardingService`. Only onboarding state goes through the service abstraction.

## Test Structure

Tests mirror the `lib/` directory structure: `test/core/`, `test/data/`, `test/presentation/`

End-to-end tests use real data and APIs. Shared fakes and fixtures for unit and widget tests live in `test/helpers/`.

- `FakePollenApiService` — fake for `PollenApiService`
- `FakePollenRepository` — fake for `PollenRepository`
- `FakeOnboardingService` — fake for `OnboardingService`
- `test_data.dart` — shared fixture data

Use `fakeAsync` (from the `fake_async` package) for time-dependent and async tests.

`integration_test/screenshot_test.dart` — screenshot capture integration test.
Run via the screenshot pipeline script, NOT via `flutter test` (requires a running emulator).

## Screenshot Pipeline

Captures Play Store screenshots across 3 emulator profiles (phone, tablet_7, tablet_10).
The script drives `integration_test/screenshot_test.dart` via `flutter drive`.

```bash
# One-time: install system image and create AVDs (arm64-v8a required on Apple Silicon)
sdkmanager "system-images;android-34;google_apis;arm64-v8a"
./scripts/capture_screenshots.sh --setup

# Capture screenshots for a specific device
./scripts/capture_screenshots.sh phone
./scripts/capture_screenshots.sh tablet_7
./scripts/capture_screenshots.sh tablet_10
```

Raw captures land in `assets/screenshots/raw/` (gitignored). Store-ready PNGs go to
`assets/screenshots/store/{phone,tablet_7,tablet_10}/` (checked in).

**Impeller gotcha**: `convertFlutterSurfaceToImage()` (required by the integration_test
framework for screenshot capture) does not work with Flutter's Impeller rendering backend —
it hangs silently. The script passes `--no-enable-impeller` to `flutter drive` to force the
Skia backend for the screenshot run only.

## Build Tagging

When bumping the version in `pubspec.yaml` for a new build, commit the matching Serbian Play Store changelog with it. Follow the [release checklist](docs/play_store.md#version) to verify the release commit before tagging it with `v<version>`.

## Serbian Google Play listing

For title or short-description work, follow the [store listing workflow](docs/play_store.md#store-listing-play-console). Record the app’s commit before editing `aso/sr.json`. From the companion `serbia-open-data-website` checkout, run the checker with this app’s absolute checkout or worktree path.

```sh
./scripts/aso check udahni --app-dir /path/to/app --locale sr --base REF --fields title
./scripts/aso verify-live udahni --app-dir /path/to/app --locale sr --country RS
```

Use the recorded commit for `REF` and the requested fields for `--fields`. A draft is ready once the check passes and the exact copy diff has been reviewed. Publish only when requested. Record the dated Play Console baseline before publication and verify the requested fields on the public Serbian storefront afterwards. Pending review or unavailable readback leaves publication unverified. For growth claims, compare Serbian listing visitors and first-time installs over the agreed window.

## Government attribution

Keep `assets/government_sources.json` as the bundled source of the exact About
disclaimer and official dataset links. Keep Serbian full-description copy at
`aso/sr-full-description.txt`, with the same disclaimer in the first paragraph
and every source URL on its own line. Follow [full-description checks](docs/play_store.md#government-attribution-and-full-description-checks):
standalone Flutter checks run offline after dependency setup; the companion
`scripts/aso check-sources` checks the draft, and `verify-live --fields full_description`
checks the public listing only after separately authorized publication.

Run `flutter test --no-pub test/government_disclosure_test.dart` for the focused
build check. It reaches About through the actual app navigation offline and pins
the exact disclaimer and required source destinations independently of the asset.

Android's `checkGovernmentDisclosure` task is required by `preBuild` in debug,
profile, and release modes, and runs the offline listing and reachable-UI tests.
Do not bypass this check when preparing APKs or app bundles.
