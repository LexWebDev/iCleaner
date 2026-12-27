#!/bin/bash
# Сверяет тексты из последней сборки с каталогом переводов. Сначала нужно собрать приложение.
# check-translations.sh [папка сборки]
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
objects="${1:-.build/tests}/Build/Intermediates.noindex/iCleaner.build/Debug/iCleaner.build"
catalog="App/Resources/Localizable.xcstrings"
copy="$(mktemp -d)/Localizable.xcstrings"
arguments=()

while IFS= read -r -d '' file; do
  arguments+=(--stringsdata "$file")
done < <(find "$objects" -name '*.stringsdata' -print0)

[[ ${#arguments[@]} -gt 0 ]] || {
  echo "Сборки нет в $objects." >&2
  exit 1
}

cp "$catalog" "$copy"
xcrun xcstringstool sync "$copy" "${arguments[@]}"

python3 -I - "$catalog" "$copy" <<'PYTHON'
import json
import sys

catalog, used = (json.load(open(path, encoding="utf-8"))["strings"] for path in sys.argv[1:])
missing = sorted(set(used) - set(catalog))
incomplete = sorted(
    key for key, entry in catalog.items()
    if entry.get("shouldTranslate", True) and set(entry.get("localizations", {})) != {"uk", "ru", "en"})

for key in missing:
    print(f"Нет в каталоге: {key}")
for key in incomplete:
    print(f"Не на всех языках: {key}")
sys.exit(bool(missing or incomplete))
PYTHON
