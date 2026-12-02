#!/usr/bin/env bash
# ABOUTME: Scores the app's Google Play visibility with the vendored aso library (optional network tool).
# ABOUTME: Needs Node.js 22.12+ and `npm install --omit=dev` in tool/aso; throttling may apply, so it is not part of CI.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
package="$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["package"])' "$root/aso/sr.json")"

if [ ! -d "$root/tool/aso/node_modules" ]; then
  echo "Install scorer dependencies with npm install --omit=dev inside tool/aso." >&2
  exit 1
fi
node "$root/tool/aso/score-app.js" "$package" rs
