---
name: release
description: Build a signed Android bundle, verify and tag the release commit, and create a GitHub Release.
---

## Release Build

1. Set the intended `X.Y.Z+N` version in `pubspec.yaml` and write the Serbian release notes to `fastlane/metadata/android/sr/changelogs/N.txt`, where `N` is the new build number. Run the required Flutter checks and commit both files together after they pass.
2. From the repository root, assign the chosen version to `release_version` in the same Bash invocation as this block. Run the block as one command. If it fails, stop the release workflow. The checked commit is the commit that receives the tag.

   ```bash
   release_commit=$(git rev-parse --verify 'HEAD^{commit}') &&
     ruby scripts/check-release.rb "$release_version" "$release_commit" &&
     git tag "v$release_version" "$release_commit"
   ```

3. Check Android signing. From the tagged commit, build the AAB using the [Play Store build instructions](../../../docs/play_store.md#build), with checkout verification before and after the build. Assign the chosen version to `release_version` in the same Bash invocation as this block. Run the block as one command and stop if it fails. Ignored signing configuration and build outputs are allowed.

   ```bash
   release_commit=$(git rev-parse --verify 'HEAD^{commit}') &&
     ruby scripts/check-release.rb "$release_version" "refs/tags/v$release_version" --checkout --expected-commit "$release_commit" &&
     ./scripts/build-release.sh &&
     ruby scripts/check-release.rb "$release_version" "refs/tags/v$release_version" --checkout --expected-commit "$release_commit"
   ```

4. Verify the AAB with `jarsigner -verify build/app/outputs/bundle/release/app-release.aab`.
5. Once the release commit is on GitHub and tagging succeeds, push that exact tag. Create the GitHub Release with `gh release create --verify-tag`, using the pushed tag, the signed AAB, and the committed notes. For Google Play submission, use `bundle exec fastlane android production version:X.Y.Z+N` from that tagged commit. The lane builds its own bundle and rechecks the checkout before uploading.
