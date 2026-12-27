#!/bin/bash
# Собирает «Что нового» для версии на всех языках. Английский обязателен, остальные можно пропустить.
# notes.sh <версия>
set -euo pipefail

version="$1"
cd "$(git rev-parse --show-toplevel)"

section() {
  awk -v title="## $version" '$0 == title { inside = 1; next } /^## / { inside = 0 } inside' "$1" | sed '/./,$!d'
}

[[ -n "$(section CHANGELOG.md)" ]] || {
  echo "в CHANGELOG.md нет раздела «## ${version}»" >&2
  exit 1
}

# Заголовки с кодом языка читает iCleaner, см. App/Updates/ReleaseNotes.swift.
for language in en uk ru; do
  file="CHANGELOG.$language.md"
  [[ "$language" != "en" ]] || file="CHANGELOG.md"
  text="$(section "$file")"

  if [[ -n "$text" ]]; then
    printf '## %s\n\n%s\n\n' "$language" "$text"
  else
    echo "Внимание: в $file нет версии $version, там покажется английский текст." >&2
  fi
done
