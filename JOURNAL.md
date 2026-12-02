# Project Journal

## 2026-04-14: Project Retrospective — Full State Capture

### What is this app?

**Udahni** ("Breathe in") is a Flutter app that displays real-time pollen and allergen data
for Serbia, sourced from the Serbian government's open data API at `http://77.46.150.200`.
It tracks 26 allergens across 29 monitoring stations. The app is in **Closed Testing** on
Google Play and targeting production release.

- **Package name:** `com.serbiaOpenData.udahni`
- **Display name:** "Udahni" (Android), "Alergeni" (iOS) — naming inconsistency exists
- **Version:** 1.1.0+3 (tagged as `v1.1.0`)
- **Repo:** https://github.com/rus89/alergeni.git

### Architecture

MVVM with Provider. Three layers:
- `core/` — config, constants, errors (AppError sealed class), helpers, theme
- `data/` — models (7), services (PollenApiService), repositories (PollenRepository with caching)
- `presentation/` — viewmodels (3: Home, Map, PersonalAllergen), screens (5), widgets (11)

Data flow: REST API → PollenApiService (with retry/backoff) → PollenRepository (with in-memory
cache) → ViewModels (ChangeNotifier) → Screens/Widgets (context.watch)

No domain/use-case layer. ViewModels call repository directly.

### Key technical details

- **API is plain HTTP** — Android has a network_security_config exception for `77.46.150.200`
- **Two distinct API paths:** `/api/opendata/*` for most endpoints, `/api/site/{id}/` for
  weekly summaries (different base path, not under opendata)
- **Retry logic:** Exponential backoff, 300ms base, 4s cap, max 3 retries. Retries on 408,
  429, 5xx, SocketException, TimeoutException, ClientException
- **Batch concentration fetching:** Three-strategy fallback (`id__in=`, repeated `id=` params,
  then chunked individual fetches in groups of 6)
- **Persistence:** SharedPreferences for selected location ID and personal allergen IDs
- **Off-season:** October through January. Auto-detected, shows dialog
- **Historical data fallback:** If today has no data, tries 1 year ago, then 2 years ago
- **Geolocator** for nearest-station detection (GPS)
- **All UI text is in Serbian**

### Dependencies (runtime)

flutter_map, geolocator, http, latlong2, provider, shared_preferences — all standard, no
exotic deps.

### Development history

80 commits over ~10 weeks (Jan 26 – Apr 2, 2026), entirely by Milan.

**Phase 1 (Jan 26-27):** Foundation — models, repository, first widgets
**Phase 2 (Feb 2-4):** Core screens (Home, About, Map) + navigation
**Phase 3 (Feb 6):** UI polish — status cards, icons, theming
**Phase 4 (Feb 9-10):** Major MVVM refactor — extracted ApiService, ViewModels, ApiConfig
**Phase 5 (Feb 11):** Data enrichment — Site model, map legends, shared state widgets
**Phase 6 (Feb 12):** Feature sprint — GPS, persistence, responsive layout, release config (19 commits in one day!)
**Gap (Feb 13 – Mar 29):** No commits for 46 days
**Phase 7 (Mar 30):** Added CLAUDE.md engineering guidelines
**Phase 8 (Apr 1-2):** Production readiness with AI assistance (Claude Opus 4.6):
  - Typed error handling (AppError sealed class)
  - Personal allergen selection + highlighting
  - Smart first-run experience
  - Version bump to 1.1.0+3

### What was delivered in v1.1.0

Three features per the design spec at `docs/superpowers/specs/2026-04-02-production-readiness-design.md`:
1. Smart first-run experience — auto-location + contextual hints
2. Personal allergen profile — selection screen + highlighting in top allergens card
3. Typed error handling — AppError sealed class wired through all layers

All three were implemented and reviewed. ABOUTME headers added to all files.

### Known issues & technical debt

1. **Test coverage is very thin** — only 2 test files (AppError + PersonalAllergenViewModel).
   No tests for HomeViewModel (606 lines), PollenApiService (420 lines), MapViewModel,
   PollenRepository, any screen, or any widget. This conflicts with the TDD mandate in
   CLAUDE.md.
2. **Hardcoded version in AboutScreen** — shows "Verzija 1.0.0" while pubspec has 1.1.0+3.
3. **Potentially unused widgets** — PollenStatusCard, OffSeasonMessage, and AllergenCard may
   not be referenced by any current screen (holdovers from earlier UI iterations).
4. **MapViewModel sequential prefetching** — fetches site data for 29 locations one-by-one
   in a for-loop. Could be slow.
5. **HTTP-only API** — no HTTPS. The API server itself doesn't support TLS.
6. **Name inconsistency** — "Udahni" on Android, "Alergeni" on iOS.
7. **Play Store release checklist** has unchecked items — see PLAY_STORE_RELEASE_CHECKLIST.md.
8. **Stale branches** — `refactor/extract-level-helper` and `xenodochial-noyce` are fully
   merged, could be cleaned up.

### What was explicitly scoped out (from design spec)

- Push notifications
- Historical data / trend charts
- Onboarding tutorial screens
- Offline data caching
- Dark mode
- Localization beyond Serbian
- Home screen widgets

### File size watchlist

Largest files that may need attention:
- `home_view_model.dart` — 606 lines (complex, lots of state)
- `map_screen.dart` — 530 lines
- `pollen_api_service.dart` — 420 lines
- `about_screen.dart` — 420 lines
- `home_screen.dart` — 360 lines

### Tags

- `v1.0.0+1` — initial stable release (per-resource error tracking)
- `v1.0.0+2` — build number bump
- `v1.1.0` — production readiness release (points to commit 861aa85, version 1.1.0+3)

## 2026-04-21: Next-sprint handoff (tester feedback)

### Current state

- Version `1.1.1+6` on `main` (commit `894f476`). Tree clean.
- App is in **Closed Testing** on Google Play, **waiting for production approval**. Do not land risky work while review is pending.
- Last sprint (2026-04-20) shipped: privacy policy + rate-app entries in Settings, `in_app_review` wired via `external_actions.dart`, fix so explicit rate action opens Play Store listing directly for sideloaded APKs.

### Tester-feedback sprint backlog (priority order, Milan-confirmed 2026-04-20)

Source: `docs/test/com.serbiaOpenData.udahni_feedback.pdf`. Mirrored in auto-memory at
`project_tester_sprint_backlog.md`.

1. **User feedback collection** — in-app way for users to send feedback (likely `mailto:` intent from Settings, matching the `external_actions.dart` pattern we just used for privacy/rate).
2. **Map performance** — parallelise the 29 sequential per-location fetches in `MapViewModel`.
3. **Dark mode** — re-prioritised despite earlier scope-out in the 2026-04-02 design spec.
4. **Accessibility** — screen-reader labels, contrast, larger-touch-target audit.
5. **Push notifications** — re-prioritised despite earlier scope-out.

**Compatibility testing** — resolved 2026-04-21: use **Firebase Test Lab** (runs the built APK/IPA against a device matrix in Google's cloud; supports Robo tests without any test code, plus instrumented tests). No Firebase SDK integration required — Test Lab consumes the build artefact directly. Milan has already tried it; treat this as "formalise into the workflow" rather than "evaluate from scratch".

### Tradeoffs to resolve before planning

- **Item 1 scope.** `mailto:` is the simplest option and fits the `external_actions.dart` +
  `url_launcher` pattern. Open question: pre-fill subject and body with app version + device
  info so triage doesn't require follow-up? Or keep scope to a plain mailto and move on?
- **Item 2 trap.** `PollenApiService` already has a batch-fetch path with a three-strategy
  fallback (`id__in=`, repeated `id=`, chunked groups of 6). **Before** we `Future.wait` 29
  parallel requests through retry/backoff against a non-TLS server, verify whether
  `MapViewModel` can use the existing batch endpoint. Bounded concurrency (5–6 in-flight) is
  the fallback, not the first approach.
- **Item 3 vs item 5 sizing.** Dark mode is the biggest design lift; push is the biggest
  infrastructure lift (Firebase/APNs, permissions, server trigger for daily alerts). Items 1,
  2, 4 can ship incrementally — one option is to bundle 1+2+4 in one sprint and give 3 and 5
  each their own sprint. Decision pending.
- **Firebase SDK timing.** Decision 2026-04-21: **defer** Firebase SDK integration (Crashlytics, Performance, Analytics, FCM) until after Play Store production approval lands. Rationale: SDK adds launch-time network calls and requires Play Store data-safety disclosure updates — not worth perturbing a pending review. When push (item 5) becomes its own sprint, FCM comes with the SDK addition for free, so bundle them.

### What to do next session

1. Read this entry.
2. Read `project_tester_sprint_backlog.md` to confirm ordering still holds.
3. Ask Milan which item to plan first and resolve the open tradeoffs above for that item
   before writing code.
4. Do **not** resurface multilingual (see auto-memory `feedback_multilingual_silence.md`).

## 2026-11-30 — Latest station measurements

The public pollen API orders results by date from oldest to newest. For Zeleno Brdo, the first page of the recent window ended on 25 September 2026, while `page=last` contained the 1 November measurement. The home screen starts recent searches on the last page and follows the previous-page link when necessary. The API sometimes omits `page` in the link back to page 1.

Pollen records with no concentration IDs provide no readings. The API can also report an explicit zero, which the home screen displays with its measurement date.

## 2026-11-30 — Home station attribution

Home clears station data on a station change and publishes results only for the latest request. Pollen and weekly summary records carry a location ID, and each concentration carries its pollen record ID. The weekly share needs daily measurements for the station and reporting week.

## 2026-11-30 — Home readings during outages

Home stores the station directory, allergen labels, and each station's latest measured daily snapshot in SharedPreferences. The station picker and saved measurement appear before the network refresh completes. Empty, older, and failed refreshes preserve the last available reading. The measurement date drives the existing historical label. Weekly summaries are fetched separately.

## 2026-11-30 — Map station summaries and search

Weekly summaries use the per-station `/api/site/{id}/` endpoint. The map runs up to four requests at a time. A station opened from a marker or the searchable list takes the next slot, followed by the saved Home station, stations in the current viewport, and remaining stations. Each successful response updates its marker. Successful empty responses are cached and failed requests can be retried from station details. Opening details from the list preserves the saved Home station.

## 2026-11-30 — Saved allergens on Home

Moji alergeni joins saved allergen IDs with the selected station's daily snapshot and uses its measurement date. A measured zero displays as `0 zrna/m³`. An absent reading displays as `Nema podataka`. The section retains saved selections while a station loads, and its empty state opens the profile's allergen settings.

## 2026-11-30 — SEPA pollen HTTPS verification

The [published pollen API](https://data.gov.rs/sr/datasets/polen-api/) served daily and weekly JSON over HTTP at `77.46.150.200`. The host refused connections on port 443. The catalog's HTTPS station resource link redirected to HTTP.

SEPA's [consolidated HTTPS archive](https://data.gov.rs/sr/datasets/polen-objedinjeni-podatsi-od-2016-godine/) matched all three measured values in the 2 November Novi Beograd sample. It publishes a full CSV keyed by station and allergen names. The [SEPA pollen website](https://sepa.gov.rs/polen/) uses an HTTPS service that returned the same maximum level and week number for Novi Beograd and Zeleno Brdo, with one extra level-zero row per station. Public documentation for third-party use of that service was unavailable.

The HTTPS investigation is closed. Udahni uses the published HTTP feed for daily readings and weekly summaries. Android permits cleartext traffic only for the API host.

## 2026-11-30 — Git task checks

`57aeecf` and `63bb3b9` have equivalent patches on the two sides of merge `22bc8a6`.
The pre-integration report marks this case with `=`. The finish check fetches
`origin/main` and verifies that the task's result commit is reachable from it.


## 2026-12-01 — Shared Serbia Open Data identity

Udahni names its first tab Pregled, including its app bar, tooltip and introductory card. The three apps use Udahni’s centered identity header followed by the overview, independence and source cards, then publisher, rating, feedback and privacy actions. Udahni credits the SEPA pollen feed and keeps its monitoring details and allergen reference below the actions. Allergen failures are scoped to the reference section with a retry; static app information remains available offline. Existing measurement dates and saved-reading status already cover overview freshness in Serbian.

ExternalActions opens both web and email destinations. Failed platform handlers show a selectable address and a copy action, including from the existing privacy settings path. Feedback includes Udahni and package version when metadata is available. The existing Provider architecture, Flutter analyze/test CI, and dependencies cover this bounded work; no additional harness bundle or hooks are needed.

## 2026-12-01 — Udahni launcher identity

The approved pollen mark lives in `assets/icon/icon.svg`. `python3 scripts/generate_icons.py`
uses the installed `rsvg-convert` and existing `flutter_launcher_icons` dependency to render
Android, iOS, web, Windows, macOS, About, and the 512px Play metadata icon. Android's
transparent foreground and white monochrome alpha layer use a centered 72-unit viewport
within the 108-unit layer; generator inset is zero. This retains the reviewed two-thirds
symbol width inside the visible launcher mask. The icon set name stays AppIcon; the script
preserves Xcode settings because the launcher's Xcode setting matcher also matches the
unrelated Swift asset-symbol setting. No dependencies, release version, or tags change.

## 2026-12-01 — ASO completion checks

Serbian title and short-description expectations are versioned in `aso/sr.json`.
The companion website repository provides shared draft and live-store checks.
The app production lane skips listing metadata and screenshots, so bundle
publication cannot establish that approved listing copy is publicly visible.
Download outcomes need a dated Console baseline and a later seasonal comparison.

## 2026-12-01 — ASO agent entry instructions

The root `AGENTS.md` points Codex agents to the store listing workflow and its
draft and live verification gates. A separate app worktree must be passed with
`--app-dir` so the checker reads the copy being reviewed.

## 2026-12-01 — README for app visitors

The README leads with the pollen question Udahni answers and its Google Play link, followed by measurement dates, saved readings and missing-data limits. Runtime behavior in the Home ViewModel and the existing SEPA verification entry support the freshness wording. Removed fixed test counts, real-time wording and the outdated claim that caching is only in memory. The tracked store screenshots predate the current overview and launcher identity, so the README does not present them as current UI. Existing agent and release docs retain the detailed contributor workflow.

## 2026-12-01 — Shared agent tools

The Git task checker and both shared skills travel with the app so a standalone checkout can use them. Each skill has one source under `.agents/skills/` and a local Claude discovery link.

## 2026-12-02 — Government attribution in About and Serbian listing

About reads the exact independence sentence and official source destinations
from bundled `assets/government_sources.json`; offline availability does not
depend on loading remote data. Source links retain existing platform actions.
The Serbian full description now lives at `aso/sr-full-description.txt`, with the
same sentence in its first paragraph and official URLs on separate lines.
Publication remains separate from preparing and checking this draft.

The SEPA POLEN - API catalog describes the concentrations, allergens and
locations used by PollenApiService. The public Serbian listing was read on
2 December 2026. Its useful introduction, map, saved-station and medical-limit
copy was retained; unsupported year-trend claims and the unrelated MUP wording
were removed. Current measurement-date, saved-reading and personal-allergen
behavior grounds the replacement wording.

The exact disclaimer is placed in the identity header immediately below the
publisher so it is visible on opening About on a phone. The focused build test
asserts initial-viewport visibility before scrolling and pins every required
source URL independently of the asset. Asset I/O gets real event-loop turns with a bounded frame check; no timed
I/O sleep is used.

## 2026-12-02 — Project Dart and Flutter MCP

The repository registers the SDK’s Dart MCP server for supported agents so a
trusted clone can use live Flutter inspection. The Explorer pilot attached to
a running Android debug app and the server returned the visible widget tree
and a controlled Flutter runtime error.

## 2026-12-02 — Require upload signing for Android release builds

Gradle checks the keystore file, alias, and passwords in `preReleaseBuild`.
Missing signing configuration previously selected the debug key, which could
produce a bundle that Google Play rejects. Keep the check on the release task
so debug and profile builds can run on checkouts without the upload keystore.

## 2026-12-02 — Match force pushes by destination

The shared Bash safety hook checks force flags anywhere in a push and checks
the destination of each forced `+` refspec. Keep lease-only pushes allowed.
Run `scripts/test-hooks.sh` to verify command strings without executing pushes.

## 2026-12-02 — Check Android prebuild gates locally

`scripts/check-android.sh` uses a temporary copy of current working files for
the debug disclosure check and an expected release rejection without signing
inputs. The copy preserves local signing configuration and build artifacts.
GitHub Actions runs the same check on pull requests and pushes to `main` to
verify Gradle wiring in a clean checkout.

## 2026-12-02 — Top-5 repo integration and release automation

- Flutter SDK pin moved to `.fvmrc`; both CI jobs read it via `flutter-version-file`.
- `tool/compliance/` vendors the app-store-compliance guard (mjmirza/app-store-compliance @ d48a5e16); `tool/aso/` vendors facundoolano/aso (ece0625e, reference only).
- Fastlane `production` lane now uploads the Serbian listing; new metadata-only `listing` lane. Both are gated on the companion `aso` checker via `ASO_TOOL` and regenerate supply metadata with `scripts/sync-play-metadata.sh`.
- New `.github/workflows/release.yml` runs Flutter checks and the compliance guard on `v*` tags.
- DSH project skills: `.dsh/skills/play-listing` and `.dsh/skills/release-production`.
- Known guard finding: `FLUTTER-PRIVACY-MANIFEST-MISSING` (iOS-only) blocks release tags until an app-level PrivacyInfo.xcprivacy lands or the job is relaxed.

## 2026-12-02 — Verify the release tools without publishing

The listing lane selects an active production version because Fastlane 2.242
resolves a release even for metadata-only edits. It skips bundles and release
notes. The offline lane test exercises Supply with a fake Play client.
Screenshot sync mirrors the flat or profiled phone set and both tablet profiles.
The release-tag guard now checks Git-visible sources and fails on blocked
findings. Runner includes an app-level privacy manifest for required-reason APIs.

The optional visibility scorer passes the package ID as a string and uses
Google Play scraper 10.1.4. Google Play can return an explicit null autocomplete
list for an unmatched prefix, which is equivalent to zero suggestions.
