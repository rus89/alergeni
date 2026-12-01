#!/usr/bin/env bash
# ABOUTME: Reports when Git is not using this checkout's pre-commit checks.
# ABOUTME: Runs locally when Claude starts a session and does no Flutter work.
set -eu

cd "${CLAUDE_PROJECT_DIR:?}"
hook=$(git rev-parse --git-path hooks/pre-commit)
if [[ ! -x "$hook" || ! "$hook" -ef .githooks/pre-commit ]]; then
  printf '%s\n' 'Check Git hook setup in AGENTS.md: enable .githooks or have your existing pre-commit hook call .githooks/pre-commit.'
fi
