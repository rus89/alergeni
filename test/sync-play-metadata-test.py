#!/usr/bin/env python3
# ABOUTME: Exercises Play metadata synchronization in disposable app directories.
# ABOUTME: Covers canonical copy, both screenshot layouts, stale cleanup and failure safety.
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/sync-play-metadata.sh"
PROFILES = {"phone": "phoneScreenshots", "tablet_7": "sevenInchScreenshots", "tablet_10": "tenInchScreenshots"}


class SyncMetadataTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix="play sync ")
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / "scripts").mkdir()
        shutil.copy2(SCRIPT, self.root / "scripts/sync-play-metadata.sh")
        (self.root / "aso").mkdir()
        self.copy = {"title": "Naslov", "short_description": "Kratak opis"}
        (self.root / "aso/sr.json").write_text(json.dumps(self.copy))
        (self.root / "aso/sr-full-description.txt").write_text("Potpuni opis.\n")
        self.store = self.root / "assets/screenshots/store"
        self.store.mkdir(parents=True)
        self.meta = self.root / "fastlane/metadata/android/sr"
        self.images = self.meta / "images"
        self.images.mkdir(parents=True)
        (self.images / "icon.png").write_bytes(b"icon")
        (self.images / "featureGraphic.png").write_bytes(b"feature")
        (self.images / "tvScreenshots").mkdir()
        (self.images / "tvScreenshots/unrelated.png").write_bytes(b"tv")

    def run_sync(self, success=True):
        result = subprocess.run(["bash", str(self.root / "scripts/sync-play-metadata.sh")], capture_output=True, text=True)
        self.assertEqual(result.returncode == 0, success, result.stdout + result.stderr)
        return result

    def snapshot(self):
        return {str(p.relative_to(self.meta)): p.read_bytes() for p in self.meta.rglob("*") if p.is_file()}

    def test_flat_phone_and_profile_tablets_are_deterministic(self):
        (self.store / "screen one.png").write_bytes(b"phone")
        for profile in ("tablet_7", "tablet_10"):
            (self.store / profile).mkdir()
            (self.store / profile / "first.png").write_bytes(profile.encode())
        self.run_sync()
        self.assertEqual((self.images / "phoneScreenshots/screen one.png").read_bytes(), b"phone")
        for profile in ("tablet_7", "tablet_10"):
            self.assertEqual((self.images / PROFILES[profile] / "first.png").read_bytes(), profile.encode())
        self.assertEqual((self.meta / "title.txt").read_text(), "Naslov\n")
        self.assertEqual((self.meta / "short_description.txt").read_text(), "Kratak opis\n")
        self.assertEqual((self.meta / "full_description.txt").read_bytes(), (self.root / "aso/sr-full-description.txt").read_bytes())
        before = self.snapshot()
        mtimes = {p: p.stat().st_mtime_ns for p in self.meta.rglob("*") if p.is_file()}
        self.run_sync()
        self.assertEqual(self.snapshot(), before)
        self.assertEqual({p: p.stat().st_mtime_ns for p in mtimes}, mtimes)

    def test_profile_rename_and_removal_clear_stale_output(self):
        for profile in PROFILES:
            (self.store / profile).mkdir()
            (self.store / profile / "old.png").write_bytes(b"old")
        self.run_sync()
        (self.images / "phoneScreenshots/notes.txt").write_bytes(b"notes")
        (self.store / "phone/old.png").rename(self.store / "phone/new.png")
        shutil.rmtree(self.store / "tablet_7")
        (self.store / "tablet_10/old.png").unlink()
        self.run_sync()
        self.assertFalse((self.images / "phoneScreenshots/old.png").exists())
        self.assertEqual((self.images / "phoneScreenshots/new.png").read_bytes(), b"old")
        for name in ("sevenInchScreenshots", "tenInchScreenshots"):
            self.assertFalse((self.images / name).exists())
        shutil.rmtree(self.store)
        self.run_sync()
        self.assertEqual(list((self.images / "phoneScreenshots").iterdir()), [self.images / "phoneScreenshots/notes.txt"])
        self.assertEqual(self.snapshot()["images/icon.png"], b"icon")
        self.assertEqual(self.snapshot()["images/featureGraphic.png"], b"feature")
        self.assertEqual(self.snapshot()["images/tvScreenshots/unrelated.png"], b"tv")

    def test_ambiguous_phone_layout_fails_before_changes(self):
        (self.store / "flat.png").write_bytes(b"flat")
        (self.store / "phone").mkdir()
        (self.store / "phone/profile.png").write_bytes(b"profile")
        before = self.snapshot()
        self.assertIn("both", self.run_sync(False).stderr)
        self.assertEqual(self.snapshot(), before)

    def test_invalid_copy_fails_before_changes(self):
        (self.root / "aso/sr.json").write_text("{}")
        before = self.snapshot()
        self.run_sync(False)
        self.assertEqual(self.snapshot(), before)

    def test_symlink_destination_is_rejected_without_touching_target(self):
        outside = self.root / "outside"
        outside.mkdir()
        (outside / "keep.png").write_bytes(b"keep")
        (self.images / "phoneScreenshots").symlink_to(outside, target_is_directory=True)
        self.run_sync(False)
        self.assertEqual((outside / "keep.png").read_bytes(), b"keep")


if __name__ == "__main__":
    unittest.main()
