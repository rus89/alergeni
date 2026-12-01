# ASO tasks

For Google Play title or short-description tasks, follow the [store listing workflow](docs/play_store.md#store-listing-play-console).

1. Record the app repository's baseline commit before editing `aso/sr.json`.
2. From the companion `serbia-open-data-website` checkout, run `./scripts/aso check udahni --locale sr --base REF --fields title`, replacing `REF` with that commit and `--fields` with the approved fields. Pass `--app-dir /path/to/worktree` when working in a separate app worktree. A draft finishes when this check passes and its exact copy diff is reviewed.
3. When the task requests publication, follow the publishing workflow and run `./scripts/aso verify-live udahni --locale sr --country RS`. Publication finishes when the approved fields match the live Serbian storefront. Pending review, mismatches, or unavailable observations require follow-up.
4. Record a dated Play Console baseline before publication and evaluate download outcomes after the agreed observation period.
