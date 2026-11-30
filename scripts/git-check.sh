#!/usr/bin/env bash
# ABOUTME: Reports the current worktree, index, and branch commits awaiting integration.
# ABOUTME: Verifies that a task's result commit is reachable from freshly fetched main.

set -euo pipefail

MAIN_REF=refs/remotes/origin/main

usage() {
  printf 'Usage: %s [start | finish <commit-id>]\n' "$0" >&2
  exit 2
}

start() {
  local branch status staged pending

  branch=$(git symbolic-ref --quiet --short HEAD) ||
    branch="detached HEAD at $(git rev-parse --short HEAD)"
  printf 'Branch: %s\nWorktree: %s\n' "$branch" "$worktree"

  status=$(git --no-optional-locks status --short --untracked-files=normal)
  printf '\nWorktree status\n%s\n' "${status:-(clean)}"

  staged=$(git diff --cached --name-status)
  printf '\nStaged files\n%s\n' "${staged:-(none)}"

  printf '\nCommits awaiting integration into origin/main\n'
  if ! git show-ref --verify --quiet "$MAIN_REF"; then
    printf 'Cannot compare commits. Run git fetch origin main to populate origin/main.\n' >&2
    return 1
  fi

  pending=$(git log --right-only --cherry-mark --format='%m %h %s' "$MAIN_REF...HEAD" --)
  printf '%s\n' "${pending:-(none)}"
  if [[ -n "$pending" ]]; then
    printf '> Pending commit\n= Equivalent patch on the origin/main side of the divergence\n'
  fi
}

finish() {
  local main result
  local ancestry_status=0

  if ! git fetch --no-tags --no-write-fetch-head origin "refs/heads/main:$MAIN_REF"; then
    printf 'Could not fetch origin/main. Integration verification requires a successful fetch.\n' >&2
    return 1
  fi

  main=$(git rev-parse --verify "$MAIN_REF^{commit}")
  if ! result=$(git rev-parse --verify --quiet --end-of-options "$1^{commit}"); then
    printf 'Cannot resolve commit %s after fetching origin/main.\n' "$1" >&2
    return 1
  fi

  git merge-base --is-ancestor "$result" "$main" || ancestry_status=$?
  case "$ancestry_status" in
    0) printf 'Verified %s on freshly fetched origin/main (%s).\n' "$result" "$main" ;;
    1) printf 'Commit %s is absent from freshly fetched origin/main (%s).\n' "$result" "$main" >&2 ;;
  esac
  return "$ancestry_status"
}

case "${1:-start}" in
  start) [[ $# -le 1 ]] || usage ;;
  finish) [[ $# -eq 2 ]] || usage ;;
  *) usage ;;
esac

if ! worktree=$(git rev-parse --show-toplevel); then
  printf 'Run this check from inside a Git worktree.\n' >&2
  exit 1
fi
cd "$worktree"

case "${1:-start}" in
  start) start ;;
  finish) finish "$2" ;;
esac
