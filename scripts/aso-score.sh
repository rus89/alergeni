#!/usr/bin/env bash
# ABOUTME: Scores the app's Google Play visibility with the vendored aso library (optional network tool).
# ABOUTME: Needs Node.js and a one-time `npm install` in tool/aso; throttling may apply, so it is not part of CI.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
package="$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["package"])' "$root/aso/sr.json")"

if [ ! -d "$root/tool/aso/node_modules" ]; then
  echo "First run: npm install inside tool/aso (vendored from facundoolano/aso, unmaintained since 2023)." >&2
  exit 1
fi
node "$root/tool/aso/score-app.js" "$package" rs
