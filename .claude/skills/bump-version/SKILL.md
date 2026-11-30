---

name: bump-version
description: Commit a Flutter version bump with Serbian release notes, then verify the release commit and tag it.
disable-model-invocation: true

---

## Version Bump Steps

1. Read the current version in `pubspec.yaml` and ask Milan for the new version and build number in `X.Y.Z+N` format.
2. Update `pubspec.yaml` and write the Serbian release notes to `fastlane/metadata/android/sr/changelogs/N.txt`, where `N` is the new build number.
3. Run the repository's required Flutter checks. After they pass, commit the version and changelog together.
4. From the repository root, assign the chosen version to `release_version` in the same Bash invocation as this block. Run the block as one command and stop if it fails. The checked commit is the commit that receives the tag.

   ```bash
   release_commit=$(git rev-parse --verify 'HEAD^{commit}') &&
     ruby scripts/check-release.rb "$release_version" "$release_commit" &&
     git tag "v$release_version" "$release_commit"
   ```

5. After the tag succeeds, show Milan the tag and the commands to push the release commit and that exact tag.
