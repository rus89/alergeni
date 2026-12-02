#!/usr/bin/env python3
# ABOUTME: Exercises the compliance wrapper against an isolated Git worktree.
# ABOUTME: Checks current source, exclusions, cleanup, and guard failure propagation.
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class ComplianceGuardTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="guard-test-")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name) / "app"
        self.root.mkdir()
        self.git("init", "-q")
        self.git("config", "core.excludesFile", "/dev/null")
        self.write("scripts/run-compliance-guard.sh", WRAPPER.read_text())
        self.write("tool/compliance/agent-os/hooks/app-store-compliance-guard.sh", """#!/bin/bash
python3 - "$1" <<'SCAN'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
print(json.dumps({str(p.relative_to(root)): p.read_text() for p in root.rglob('*') if p.is_file()}))
SCAN
exit "${FIXTURE_GUARD_EXIT:-0}"
""")

    def git(self, *args):
        return subprocess.run(["git", "-C", str(self.root), *args], check=True,
                              capture_output=True)

    def write(self, name, text):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)

    def run_guard(self, **env):
        return subprocess.run(["bash", str(self.root / "scripts/run-compliance-guard.sh")],
                              env={**os.environ, "TMPDIR": self.temp.name, **env}, capture_output=True, text=True)

    def test_scans_current_git_sources_and_excludes_local_inputs(self):
        self.write("lib/current.dart", "old")
        self.write("lib/deleted.dart", "deleted")
        self.write("lib/staged-delete.dart", "deleted")
        self.write("lib/kept.dart", "tracked despite later ignore rule")
        self.git("add", ".")
        self.write(".gitignore", "ignored/\nlib/kept.dart\n.env\nandroid/key.properties\n")
        self.write("lib/current.dart", "unstaged")
        self.write("lib/new file\nname.dart", "new source")
        (self.root / "lib/deleted.dart").unlink()
        self.git("rm", "--cached", "lib/staged-delete.dart")
        (self.root / "lib/staged-delete.dart").unlink()
        self.write("ignored/local.dart", "must not scan ignored files")
        self.write("android/key.properties", "signing secret")
        self.write(".env", "environment secret")
        self.write(".worktrees/other/lib/main.dart", "other checkout")
        self.write("build/generated.dart", "build output")
        self.write(".dsh/local.dart", "local cache")
        self.write("tool/aso/reference.dart", "vendored reference")
        self.git("add", "--force", "android/key.properties", ".env", "build/generated.dart")
        outside = Path(self.temp.name) / "outside.dart"
        outside.write_text("outside worktree")
        (self.root / "lib/link.dart").symlink_to(outside)
        before_status = self.git("status", "--porcelain=v1", "-z").stdout
        before_index = self.git("diff", "--cached", "--binary").stdout
        result = self.run_guard()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(self.git("status", "--porcelain=v1", "-z").stdout, before_status)
        self.assertEqual(self.git("diff", "--cached", "--binary").stdout, before_index)
        self.assertEqual((self.root / "lib/current.dart").read_text(), "unstaged")
        files = json.loads(result.stdout)
        self.assertEqual(files["lib/current.dart"], "unstaged")
        self.assertEqual(files["lib/new file\nname.dart"], "new source")
        self.assertIn("lib/kept.dart", files)
        for name in ["lib/deleted.dart", "lib/staged-delete.dart", "ignored/local.dart",
                     "android/key.properties", ".env", ".worktrees/other/lib/main.dart",
                     "build/generated.dart", ".dsh/local.dart", "tool/aso/reference.dart",
                     "lib/link.dart", ".git/HEAD"]:
            self.assertNotIn(name, files)
        self.assertEqual(list(Path(self.temp.name).glob("ascg.*")), [])

    def test_propagates_guard_failure(self):
        result = self.run_guard(FIXTURE_GUARD_EXIT="2")
        self.assertEqual(result.returncode, 2, result.stderr)

    def test_requires_a_git_worktree(self):
        shutil.rmtree(self.root / ".git")
        result = self.run_guard()
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("scripts/run-compliance-guard.sh", result.stdout)


WRAPPER = Path(__file__).resolve().parents[1] / "scripts/run-compliance-guard.sh"
if __name__ == "__main__":
    unittest.main()
