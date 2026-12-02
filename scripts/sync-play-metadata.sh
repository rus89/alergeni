#!/usr/bin/env bash
# ABOUTME: Regenerates Serbian Fastlane text and screenshot metadata from canonical assets.
# ABOUTME: Supports flat phone captures and phone/tablet profile folders, removing stale staged PNGs.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

python3 - "$root" <<'PY'
import json
import shutil
import sys
from pathlib import Path

root = Path(sys.argv[1])
meta = root / "fastlane/metadata/android/sr"
store = root / "assets/screenshots/store"
profiles = {
    "phone": "phoneScreenshots",
    "tablet_7": "sevenInchScreenshots",
    "tablet_10": "tenInchScreenshots",
}

# Read and validate all inputs before updating publishable metadata.
copy = json.loads((root / "aso/sr.json").read_text(encoding="utf-8"))
texts = {
    "title.txt": copy["title"] + "\n",
    "short_description.txt": copy["short_description"] + "\n",
    "full_description.txt": (root / "aso/sr-full-description.txt").read_text(encoding="utf-8"),
}
flat_phone = sorted(store.glob("*.png"))
phone = sorted((store / "phone").glob("*.png"))
if flat_phone and phone:
    sys.exit("Screenshots exist in both store/*.png and store/phone/*.png; choose one phone layout")

screenshots = {}
for profile, folder in profiles.items():
    sources = sorted((store / profile).glob("*.png"))
    if profile == "phone" and not sources:
        sources = flat_phone
    destination = meta / "images" / folder
    if destination.is_symlink() or (destination.exists() and not destination.is_dir()):
        sys.exit(f"Screenshot destination must be a directory: {destination}")
    if any(not source.is_file() for source in sources):
        sys.exit(f"Screenshot sources must be files: {store / profile}")
    screenshots[destination] = sources

meta.mkdir(parents=True, exist_ok=True)
for filename, text in texts.items():
    path = meta / filename
    data = text.encode("utf-8")
    if not path.exists() or path.read_bytes() != data:
        path.write_bytes(data)
print("Synced title.txt, short_description.txt, full_description.txt")

# These three galleries own only PNGs. Keep icons and other image types/categories.
for destination, sources in screenshots.items():
    expected = {source.name for source in sources}
    for staged in destination.glob("*.png"):
        if staged.name not in expected:
            staged.unlink()
    for source in sources:
        destination.mkdir(parents=True, exist_ok=True)
        staged = destination / source.name
        if staged.is_symlink():
            staged.unlink()
        if not staged.exists() or staged.read_bytes() != source.read_bytes():
            shutil.copyfile(source, staged)
    if destination.exists() and not any(destination.iterdir()):
        destination.rmdir()
    print(f"Synced {len(sources)} screenshots to {destination.name}")
PY
