#!/usr/bin/env bash
# ABOUTME: Tests command safety, staged-file Flutter checks, and post-edit dispatch.
# ABOUTME: Uses isolated Git fixtures and spy SDK commands without changing the checkout.
set -euo pipefail

project=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
hook="$project/.githooks/pre-commit"
settings="$project/.claude/settings.json"
post_edit="$project/.claude/hooks/after-dart-edit.js"
command_guard="$project/.claude/hooks/block-dangerous-commands.js"
[[ -x "$hook" ]] || { echo "Missing executable hook: $hook" >&2; exit 1; }
[[ -f "$settings" ]] || { echo "Missing project settings: $settings" >&2; exit 1; }
[[ -f "$post_edit" ]] || { echo "Missing post-edit hook: $post_edit" >&2; exit 1; }
node - "$settings" "$command_guard" <<'NODE'
const assert = require('node:assert/strict');
const fs = require('node:fs');
const { checkCommand } = require(process.argv[3]);
const settings = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const registered = (settings.hooks || {}).UserPromptSubmit;
if (registered && (!Array.isArray(registered) || registered.length > 0)) {
  throw new Error('Project settings must not register UserPromptSubmit hooks');
}

const push = ['git', 'push'].join(' ');
for (const args of [
  '--force origin main',
  'origin main --force',
  'origin main -f',
  'origin main -qf',
  'origin +main',
  'origin "+HEAD:refs/heads/master"',
  'origin topic:main --force',
  '--repo=origin main --force',
  'origin main --force>push.log',
  'origin main --force-with-lease --force',
  `origin main --force && ${push} origin topic --force-with-lease`,
]) {
  assert.equal(checkCommand(`${push} ${args}`).pattern?.id, 'git-force-main', args);
}

for (const args of [
  'origin main',
  'origin main --force-with-lease',
  'origin main --force-if-includes',
  'origin main # --force',
  'origin main --force --no-force',
  'origin main -oforce-option',
  '--force origin main:topic',
  '--force origin refs/tags/main',
  '--force main topic',
  '--force origin topic --push-option main',
  '--force origin topic > main',
  'origin +topic main',
  `--force origin topic && ${push} origin main`,
]) {
  assert.equal(checkCommand(`${push} ${args}`).blocked, false, args);
}

assert.equal(checkCommand(`${push} origin topic -f`, 'strict').pattern?.id, 'git-force-any');
assert.equal(checkCommand(`${push} origin +topic`, 'strict').pattern?.id, 'git-force-any');
assert.equal(checkCommand(`bash -c '${push} origin main --force'`).pattern?.id, 'git-force-main');
assert.equal(checkCommand(`${push} origin main --force-with-lease`, 'strict').blocked, false);
assert.equal(checkCommand(`${push} origin main --force`, 'critical').blocked, false);
NODE

tmp=$(mktemp -d "${TMPDIR:-/tmp}/flutter hook regression.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
main="$tmp/main repo"
worktree="$tmp/linked worktree"
bin="$tmp/spy binaries"
mkdir -p "$main/.githooks" "$main/docs" "$main/lib" "$bin" "$tmp/empty-template"
: > "$tmp/empty-global-config"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$tmp/empty-global-config"
cp "$hook" "$main/.githooks/pre-commit"
chmod +x "$main/.githooks/pre-commit"
git -c init.templateDir="$tmp/empty-template" -C "$main" init -q
git -C "$main" config user.name 'Hook Regression'
git -C "$main" config user.email hook-regression@example.invalid
printf 'seed\n' > "$main/README.md"
git -C "$main" add README.md .githooks/pre-commit
git -C "$main" -c commit.gpgsign=false commit -qm seed
git -C "$main" config core.hooksPath .githooks
git -C "$main" worktree add -qb hook-test "$worktree" HEAD

cat > "$bin/flutter" <<'SPY'
#!/usr/bin/env bash
set -u
printf 'flutter\t%s\n' "$*" >> "$HOOK_LOG"
printf 'env\tGIT_DIR=%s\tGIT_INDEX_FILE=%s\tGIT_COMMON_DIR=%s\n' \
  "${GIT_DIR-<unset>}" "${GIT_INDEX_FILE-<unset>}" "${GIT_COMMON_DIR-<unset>}" >> "$HOOK_LOG"
[[ "${FAIL_FLUTTER-}" != "$*" ]] || exit 41
SPY
cat > "$bin/dart" <<'SPY'
#!/usr/bin/env bash
set -u
printf 'dart' >> "$HOOK_LOG"
for arg in "$@"; do printf '\t%s' "$arg" >> "$HOOK_LOG"; done
printf '\n' >> "$HOOK_LOG"
cat > "$DART_INPUT"
[[ "${FAIL_DART-0}" != 1 ]] || exit 42
SPY
chmod +x "$bin/flutter" "$bin/dart"
export PATH="$bin:$PATH" HOOK_LOG="$tmp/hook.log" DART_INPUT="$tmp/dart.stdin"

commit() {
  git -C "$worktree" -c commit.gpgsign=false -c user.name='Hook Regression' \
    -c user.email=hook-regression@example.invalid commit -qm "$1"
}
expect_failure() {
  if commit "$1" > "$tmp/commit.out" 2>&1; then
    cat "$tmp/commit.out" >&2
    echo "Expected hook failure: $1" >&2
    exit 1
  fi
}
assert_flutter_sequence() {
  local expected=$1 actual
  actual=$(grep '^flutter' "$HOOK_LOG" || true)
  [[ "$actual" == "$expected" ]] || {
    printf 'Wrong Flutter dispatch:\nexpected: %s\nactual: %s\n' "$expected" "$actual" >&2
    exit 1
  }
}
assert_sdk_git_env_clear() {
  local count
  count=$(grep -c $'env\tGIT_DIR=<unset>\tGIT_INDEX_FILE=<unset>\tGIT_COMMON_DIR=<unset>' "$HOOK_LOG" || true)
  [[ "$count" -eq 2 ]] || { echo 'Flutter inherited Git repository environment in linked worktree.' >&2; exit 1; }
}

# A documentation-only commit still runs the full checks, in order.
mkdir -p "$worktree/docs" "$worktree/lib"
: > "$HOOK_LOG"
printf 'docs change\n' > "$worktree/docs/guide.md"
git -C "$worktree" add docs/guide.md
commit docs
assert_flutter_sequence $'flutter\tanalyze --no-pub\nflutter\ttest --no-pub'
! grep -q '^dart' "$HOOK_LOG" || { echo 'Formatter ran without staged Dart files.' >&2; exit 1; }
assert_sdk_git_env_clear

# Analyzer and test failures must block the commit and retain the staged blob.
printf 'analyzer failure case\n' > "$worktree/docs/analyzer.md"
git -C "$worktree" add docs/analyzer.md
analyzer_blob=$(git -C "$worktree" rev-parse :docs/analyzer.md)
: > "$HOOK_LOG"
FAIL_FLUTTER='analyze --no-pub' expect_failure analyzer
assert_flutter_sequence $'flutter\tanalyze --no-pub'
[[ $(git -C "$worktree" rev-parse :docs/analyzer.md) == "$analyzer_blob" ]] || { echo 'Analyzer failure changed the staged blob.' >&2; exit 1; }
: > "$HOOK_LOG"
FAIL_FLUTTER='test --no-pub' expect_failure test
assert_flutter_sequence $'flutter\tanalyze --no-pub\nflutter\ttest --no-pub'
[[ $(git -C "$worktree" rev-parse :docs/analyzer.md) == "$analyzer_blob" ]] || { echo 'Test failure changed the staged blob.' >&2; exit 1; }
unset FAIL_FLUTTER
commit docs-after-failures

# Formatter receives the staged blob, not partially staged working-tree content.
dart_path='lib/partially staged file.dart'
printf 'void staged(){print("staged");}\n' > "$worktree/$dart_path"
git -C "$worktree" add -- "$dart_path"
git -C "$worktree" show ":$dart_path" > "$tmp/staged.dart"
printf 'void staged() { print("working tree only"); }\n' > "$worktree/$dart_path"
cp "$worktree/$dart_path" "$tmp/working.dart"
dart_blob=$(git -C "$worktree" rev-parse ":$dart_path")
: > "$HOOK_LOG"
FAIL_DART=1 expect_failure formatter
[[ $(git -C "$worktree" rev-parse ":$dart_path") == "$dart_blob" ]] || { echo 'Formatter failure changed the staged blob.' >&2; exit 1; }
cmp "$tmp/staged.dart" "$DART_INPUT"
cmp "$tmp/working.dart" "$worktree/$dart_path"
! grep -q '^flutter' "$HOOK_LOG" || { echo 'Flutter checks ran after formatting failed.' >&2; exit 1; }
unset FAIL_DART
: > "$HOOK_LOG"
commit partial-dart
[[ $(git -C "$worktree" rev-parse "HEAD:$dart_path") == "$dart_blob" ]] || { echo 'Hook changed the committed staged Dart content.' >&2; exit 1; }
cmp "$tmp/staged.dart" "$DART_INPUT"
cmp "$tmp/working.dart" "$worktree/$dart_path"
git -C "$worktree" diff --quiet --cached || { echo 'Hook staged working-tree-only Dart changes.' >&2; exit 1; }
git -C "$worktree" diff --quiet -- "$dart_path" && { echo 'Unstaged Dart edits were lost.' >&2; exit 1; }
grep -Fq $'dart\tformat\t--stdin-name=lib/partially staged file.dart\t--output=none\t--set-exit-if-changed' "$HOOK_LOG" || {
  echo 'Formatter was not called on staged stdin with the expected arguments.' >&2; exit 1;
}
assert_flutter_sequence $'flutter\tanalyze --no-pub\nflutter\ttest --no-pub'
assert_sdk_git_env_clear

# Ordinary edits stay quiet; an edited library gets at most its own test.
post_edit_file() {
  node -e 'console.log(JSON.stringify({cwd: process.argv[1], tool_input: {file_path: process.argv[2]}}))' "$worktree" "$1" |
    CLAUDE_PROJECT_DIR="$worktree" node "$post_edit"
}
: > "$HOOK_LOG"
post_edit_file README.md
[[ ! -s "$HOOK_LOG" ]] || { echo 'PostToolUse ran Flutter/Dart for a non-Dart edit.' >&2; exit 1; }
mkdir -p "$worktree/test"
touch "$worktree/test/partially staged file_test.dart"
post_edit_file "$dart_path"
assert_flutter_sequence $'flutter\ttest --no-pub test/partially staged file_test.dart'

echo 'Hook regression checks passed.'
