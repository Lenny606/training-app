#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root/flutter"

args=(--release --base-href /app/ --dart-define-from-file=env/web.json)
if flutter build web --help | grep -q -- '--pwa-strategy'; then
  args+=(--pwa-strategy=none)
fi

flutter build web "${args[@]}"

rm -rf "$root/public/app"
cp -r build/web "$root/public/app"
