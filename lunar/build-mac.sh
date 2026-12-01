#!/usr/bin/env bash
# Paseo Lunar: build "Paseo Lunar.app" into packages/desktop/release/mac*/ and verify
# its (ad hoc) signature. Nothing is installed; copying into /Applications is manual.
#
# Usage: lunar/build-mac.sh            full build (server, app, desktop)
#        lunar/build-mac.sh --pack     re-package only, reusing the last build output
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

if [ "${1:-}" = "--pack" ]; then
  (cd packages/desktop && npx electron-builder --config electron-builder.yml --publish never --dir)
else
  npm run build:desktop -- --publish never --dir
fi

APP=""
for dir in packages/desktop/release/mac*/; do APP="${dir}Paseo Lunar.app"; break; done
[ -d "$APP" ] || { echo "Paseo Lunar.app not found under packages/desktop/release/mac*/" >&2; exit 1; }

codesign --verify --deep --strict "$APP"
"$APP/Contents/Resources/bin/paseo" --version >/dev/null
echo "Built and verified: $APP"
