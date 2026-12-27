#!/bin/bash
# Подписывает образ и список версий ключом обновлений.
# make-feed.sh <папка с .dmg и .txt> <адрес, где будет лежать образ>
# Ключ берётся из связки ключей этого Mac. UPDATE_KEY_FILE – пробный ключ для проверок.
set -euo pipefail

folder="$1"
address="$2"
root="$(git rev-parse --show-toplevel)"
tool="$root/.build/release/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_appcast"
key=(--account iCleaner)

if [ -n "${UPDATE_KEY_FILE:-}" ]; then
  key=(--ed-key-file "$UPDATE_KEY_FILE")
fi

"$tool" "${key[@]}" --maximum-deltas 0 --embed-release-notes --download-url-prefix "$address/" "$folder"

grep -q 'sparkle:edSignature=' "$folder/appcast.xml" || {
  echo "Список версий получился без подписи образа." >&2
  exit 1
}
