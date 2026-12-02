#!/usr/bin/env bash
# ABOUTME: Regenerates the Fastlane supply metadata for the Serbian Play listing.
# ABOUTME: Title and short description come from aso/sr.json, the full description from aso/sr-full-description.txt.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
meta="$root/fastlane/metadata/android/sr"

python3 - "$root" "$meta" <<'PY'
import json, sys
from pathlib import Path

root, meta = Path(sys.argv[1]), Path(sys.argv[2])
copy = json.loads((root / "aso" / "sr.json").read_text(encoding="utf-8"))
full = (root / "aso" / "sr-full-description.txt").read_text(encoding="utf-8")
meta.mkdir(parents=True, exist_ok=True)
(meta / "title.txt").write_text(copy["title"] + "\n", encoding="utf-8")
(meta / "short_description.txt").write_text(copy["short_description"] + "\n", encoding="utf-8")
(meta / "full_description.txt").write_text(full, encoding="utf-8")
print("Wrote title.txt, short_description.txt, full_description.txt")
PY

# Profile name followed by its Fastlane supply screenshot folder, for each store device profile.
set -- phone phoneScreenshots tablet_7 sevenInchScreenshots tablet_10 tenInchScreenshots
while [ "$#" -gt 0 ]; do
  profile="$1"
  dest="$2"
  shift 2
  src="$root/assets/screenshots/store/$profile"
  if [ -d "$src" ] && compgen -G "$src"/*.png > /dev/null; then
    mkdir -p "$meta/images/$dest"
    cp "$src"/*.png "$meta/images/$dest/"
    echo "Copied $profile screenshots to $dest"
  else
    echo "No $profile screenshots; leaving $dest untouched"
  fi
done
