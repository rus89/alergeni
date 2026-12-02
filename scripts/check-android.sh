#!/usr/bin/env bash
# ABOUTME: Checks Android disclosure wiring and release-signing rejection in a temporary copy.
# ABOUTME: Uses the current working files without copying upload keys or signing configuration.

set -euo pipefail

project=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$project"

if ! command -v jq >/dev/null; then
  printf '%s\n' 'Install jq to read the JDK selected by Flutter.' >&2
  exit 1
fi

scratch=$(mktemp -d "${TMPDIR:-/tmp}/android-check.XXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
snapshot="$scratch/project"
mkdir "$snapshot"

git ls-files -z --cached --others --exclude-standard -- \
  android aso assets lib test pubspec.yaml pubspec.lock \
  ':(exclude)android/local.properties' ':(exclude,glob)**/key.properties' \
  ':(exclude,glob)**/*.jks' ':(exclude,glob)**/*.keystore' \
  ':(exclude,glob)**/*.p12' ':(exclude,glob)**/*.pfx' |
  while IFS= read -r -d '' file; do
    if [[ -f "$file" && ! -L "$file" ]]; then
      printf '%s\0' "$file"
    fi
  done |
  tar --no-recursion --null -cf - -T - | tar -xf - -C "$snapshot"

if [[ -e "$snapshot/android/key.properties" ]]; then
  printf '%s\n' 'Temporary copy unexpectedly contains Android signing configuration.' >&2
  exit 1
fi

unset RELEASE_STORE_PASSWORD RELEASE_KEY_PASSWORD
cd "$snapshot"
printf '%s\n' 'Preparing Android tooling in a temporary copy...'
flutter build apk --debug --config-only

jdk_dir=$(flutter config --machine | jq -r '."jdk-dir" // empty')
if [[ -n "$jdk_dir" ]]; then
  export JAVA_HOME="$jdk_dir"
fi

cd android
printf '%s\n' 'Checking disclosure through the Android debug prebuild...'
./gradlew --no-daemon --console=plain :app:preDebugBuild 2>&1 | tee "$scratch/debug.log"
if ! grep -Fxq '> Task :app:checkGovernmentDisclosure' "$scratch/debug.log"; then
  printf '%s\n' 'Debug prebuild did not run :app:checkGovernmentDisclosure.' >&2
  exit 1
fi
for test_file in android_listing_disclosure_test.dart government_disclosure_test.dart; do
  if ! grep -Fq "$test_file" "$scratch/debug.log"; then
    printf 'Disclosure task did not report running %s.\n' "$test_file" >&2
    exit 1
  fi
done

printf '%s\n' 'Checking that release prebuild rejects missing upload signing...'
if ./gradlew --no-daemon --console=plain :app:preReleaseBuild >"$scratch/release.log" 2>&1; then
  cat "$scratch/release.log" >&2
  printf '%s\n' 'Release prebuild succeeded without upload signing configuration.' >&2
  exit 1
fi
if ! grep -Fxq '> Task :app:checkReleaseUploadSigning FAILED' "$scratch/release.log" ||
   ! grep -Fq 'Release upload signing is missing storeFile, keyAlias, RELEASE_STORE_PASSWORD (or storePassword), RELEASE_KEY_PASSWORD (or keyPassword).' "$scratch/release.log"; then
  cat "$scratch/release.log" >&2
  printf '%s\n' 'Release prebuild failed without the expected upload-signing rejection.' >&2
  exit 1
fi

printf '%s\n' 'PASS: Android debug prebuild ran the disclosure check.' \
  'PASS: Android release prebuild rejected missing upload signing.'
