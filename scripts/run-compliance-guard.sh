#!/usr/bin/env bash
# ABOUTME: Runs the vendored App Store Compliance Guard against a clean copy of the repo.
# ABOUTME: Excludes the guard's own rule packs, vendored references, and local-only dirs, then exits with the guard's verdict.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/ascg.XXXXXX")"
trap 'rm -rf "$work"' EXIT

if ! command -v rsync >/dev/null 2>&1; then
  echo "run-compliance-guard.sh needs rsync" >&2
  exit 1
fi

# A clean app copy: no git metadata, build output, local worktrees, vendored
# reference tools, or the guard's own rule packs (they self-trigger the scan).
rsync -a --exclude '.git' --exclude 'build' --exclude '.worktrees' \
  --exclude 'tool' --exclude '.dsh' --exclude '.dart_tool' \
  "$root/" "$work/app/"

# The guard keeps its upstream layout (agent-os/hooks + data + scripts) so it
# finds its rule pack and the privacy manifest validator next to the copy.
cp -R "$root/tool/compliance" "$work/compliance"

bash "$work/compliance/agent-os/hooks/app-store-compliance-guard.sh" "$work/app"
