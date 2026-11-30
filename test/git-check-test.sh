#!/usr/bin/env bash
# ABOUTME: Exercises Git start reports and finish verification in temporary repositories.
# ABOUTME: Uses real divergent history, equivalent patches, merges, and fetch failures.

set -euo pipefail

SCRIPT_PATH="$(cd "$(dirname "$0")/../scripts" && pwd)/git-check.sh"
TEST_DIRECTORY=$(mktemp -d "${TMPDIR:-/tmp}/git-check-test.XXXXXX")
trap 'rm -rf "$TEST_DIRECTORY"' EXIT
TEST_DIRECTORY=$(cd "$TEST_DIRECTORY" && pwd -P)

fail() {
  printf 'FAIL %s\n' "$1" >&2
  exit 1
}

assert_contains() {
  [[ "$CHECK_OUTPUT" == *"$1"* ]] || fail "expected output to contain '$1': $CHECK_OUTPUT"
}

commit_files() {
  git add -- "$@"
  git -c commit.gpgsign=false commit -qm "Add $1"
}

git init -q --bare --initial-branch=main "$TEST_DIRECTORY/origin.git"
git init -q --initial-branch=main "$TEST_DIRECTORY/publisher"
cd "$TEST_DIRECTORY/publisher"
git config user.name 'Git check test'
git config user.email 'git-check@example.invalid'
git remote add origin "$TEST_DIRECTORY/origin.git"
printf 'base\n' > base.txt
commit_files base.txt
git push -q -u origin main

git clone -q "$TEST_DIRECTORY/origin.git" "$TEST_DIRECTORY/task"
cd "$TEST_DIRECTORY/task"
git config user.name 'Git check test'
git config user.email 'git-check@example.invalid'
git switch -qc codex/git-check-test
printf 'task\n' > task.txt
commit_files task.txt
TASK_COMMIT=$(git rev-parse HEAD)
TASK_SHORT=$(git rev-parse --short HEAD)

cd "$TEST_DIRECTORY/publisher"
printf 'shared patch\n' > shared.txt
commit_files shared.txt
SHARED_COMMIT=$(git rev-parse HEAD)
git push -q origin main

cd "$TEST_DIRECTORY/task"
git fetch -q origin
git -c commit.gpgsign=false cherry-pick "$SHARED_COMMIT" >/dev/null
DUPLICATE_SHORT=$(git rev-parse --short HEAD)
printf 'staged\n' > 'staged file.txt'
git add -- 'staged file.txt'
printf 'unstaged\n' >> base.txt
printf 'untracked\n' > untracked.txt

CHECK_OUTPUT=$(bash "$SCRIPT_PATH") || fail "start report failed: $CHECK_OUTPUT"
assert_contains 'Branch'
assert_contains 'codex/git-check-test'
assert_contains 'Worktree'
assert_contains "$TEST_DIRECTORY/task"
assert_contains 'Staged files'
assert_contains 'staged file.txt'
assert_contains 'base.txt'
assert_contains 'untracked.txt'
assert_contains 'Commits awaiting integration'
assert_contains "> $TASK_SHORT"
assert_contains "= $DUPLICATE_SHORT"

if CHECK_OUTPUT=$(bash "$SCRIPT_PATH" finish "$TASK_COMMIT" 2>&1); then
  fail 'finish accepted a task commit absent from main'
fi
assert_contains "Commit $TASK_COMMIT is absent from freshly fetched origin/main"

cd "$TEST_DIRECTORY/publisher"
git fetch -q "$TEST_DIRECTORY/task" codex/git-check-test
git -c commit.gpgsign=false merge -q --no-ff -m 'Integrate task' FETCH_HEAD
RESULT_COMMIT=$(git rev-parse HEAD)
git push -q origin main

cd "$TEST_DIRECTORY/task"
if git merge-base --is-ancestor "$TASK_COMMIT" origin/main; then
  fail 'fixture needs a stale origin/main before finish'
fi
if git cat-file -e "$RESULT_COMMIT" 2>/dev/null; then
  fail 'fixture needs a result commit absent before fetch'
fi
CHECK_OUTPUT=$(bash "$SCRIPT_PATH" finish "$RESULT_COMMIT" 2>&1) ||
  fail "finish failed to verify a freshly fetched merge result: $CHECK_OUTPUT"
assert_contains "Verified $RESULT_COMMIT on freshly fetched origin/main"
git merge-base --is-ancestor "$RESULT_COMMIT" origin/main ||
  fail 'finish did not update origin/main'
CHECK_OUTPUT=$(bash "$SCRIPT_PATH" finish "$TASK_COMMIT" 2>&1) ||
  fail "finish failed to verify the integrated task commit: $CHECK_OUTPUT"

git remote set-url origin "$TEST_DIRECTORY/missing-origin.git"
if CHECK_OUTPUT=$(bash "$SCRIPT_PATH" finish "$TASK_COMMIT" 2>&1); then
  fail 'finish accepted cached ancestry after a fetch failure'
fi
assert_contains 'Could not fetch origin/main'

printf 'PASS Git start report, equivalent patches, fresh integration, and fetch failure\n'
