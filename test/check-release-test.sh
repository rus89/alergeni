#!/usr/bin/env bash
# ABOUTME: Tests release verification against committed Git snapshots.
# ABOUTME: Covers version checks and the Serbian changelog for the release build.

set -euo pipefail

SCRIPT_PATH="$(cd "$(dirname "$0")/../scripts" && pwd)/check-release.rb"
TEST_DIRECTORY=$(mktemp -d "${TMPDIR:-/tmp}/release-check-test.XXXXXX")
trap 'rm -rf "$TEST_DIRECTORY"' EXIT

fail() {
  printf 'FAIL %s\n' "$1" >&2
  exit 1
}

assert_rejected() {
  local version=$1 commit=$2 message=$3 output
  if output=$(ruby "$SCRIPT_PATH" "$version" "$commit" 2>&1); then
    fail "accepted $version at $commit"
  fi
  [[ "$output" == *"$message"* ]] || fail "expected '$message': $output"
}

git init -q "$TEST_DIRECTORY"
cd "$TEST_DIRECTORY"
git config user.name 'Release check test'
git config user.email 'release-check@example.invalid'

notes=fastlane/metadata/android/sr/changelogs
mkdir -p "$notes"
printf 'version: "1.2.3+7" # Release version\n' > pubspec.yaml
printf 'Napomene za prethodno izdanje.\n' > "$notes/6.txt"
git add -- pubspec.yaml "$notes/6.txt"
git -c commit.gpgsign=false commit -qm 'Bump version'
incomplete_commit=$(git rev-parse HEAD)

printf 'Ispravke za prikaz polena.\n' > "$notes/7.txt"
git add -- "$notes/7.txt"
assert_rejected 1.2.3+7 "$incomplete_commit" "Missing changelog $notes/7.txt"
git -c commit.gpgsign=false commit -qm 'Add Serbian release notes'
release_commit=$(git rev-parse HEAD)

assert_rejected 1.2.4+8 "$release_commit" 'pubspec.yaml has version "1.2.3+7". Expected "1.2.4+8"'
assert_rejected 1.2.3 "$release_commit" 'Expected a release version with a positive build number'
assert_rejected 1.2.3+7 missing-ref 'Cannot resolve release commit'

printf 'version: 1.2.4+8\n' > pubspec.yaml
printf '\n  \t\n' > "$notes/8.txt"
git add -- pubspec.yaml "$notes/8.txt"
git -c commit.gpgsign=false commit -qm 'Prepare another release'
assert_rejected 1.2.4+8 HEAD "Empty changelog $notes/8.txt"

printf 'version: 1.2.5+9\n' > pubspec.yaml
ln -s 7.txt "$notes/9.txt"
git add -- pubspec.yaml "$notes/9.txt"
git -c commit.gpgsign=false commit -qm 'Add a changelog symlink'
assert_rejected 1.2.5+9 HEAD "Missing changelog $notes/9.txt"

output=$(ruby "$SCRIPT_PATH" 1.2.3+7 "$release_commit") || fail "valid release rejected: $output"
[[ "$output" == *"$release_commit"* && "$output" == *"$notes/7.txt"* ]] || fail "missing verification details: $output"
printf 'PASS committed release version and Serbian changelog verification\n'
