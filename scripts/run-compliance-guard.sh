#!/usr/bin/env bash
# ABOUTME: Runs the vendored compliance guard against current Git-visible app sources.
# ABOUTME: Omits generated/local inputs and credentials while preserving uncommitted source edits.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/ascg.XXXXXX")"
trap 'rm -rf "$work"' EXIT

# Git selects tracked files plus nonignored new files; copy worktree bytes,
# not HEAD/index blobs, so edits and deletions match the app being reviewed.
python3 - "$root" "$work/app" <<'SNAPSHOT'
import os
from pathlib import Path
import shutil
import subprocess
import sys

root, target = map(Path, sys.argv[1:])
files = subprocess.check_output([
    "git", "-C", str(root), "ls-files", "--cached", "--others",
    "--exclude-standard", "-z",
]).split(b"\0")
target.mkdir()
for raw in set(files) - {b""}:
    relative = Path(os.fsdecode(raw))
    # Explicit exclusions also protect accidentally tracked local inputs.
    if relative.parts[0] in {"tool", "build", ".worktrees", ".dsh", ".dart_tool"}:
        continue
    if relative.name == ".env" or relative.name.startswith(".env."):
        continue
    if relative.as_posix() == "android/key.properties" or relative.suffix in {".jks", ".keystore"}:
        continue
    source = root / relative
    # Never follow a source symlink (including one in a parent directory).
    if any((root / Path(*relative.parts[:i])).is_symlink()
           for i in range(1, len(relative.parts) + 1)):
        continue
    if not source.is_file():
        continue
    destination = target / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)
SNAPSHOT

# Preserve the upstream layout so its rule pack and validator stay discoverable.
cp -R "$root/tool/compliance" "$work/compliance"
bash "$work/compliance/agent-os/hooks/app-store-compliance-guard.sh" "$work/app"
