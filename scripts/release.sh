#!/bin/bash
# Выпускает версию: проверяет, собирает, подписывает, спрашивает и публикует на GitHub.
# scripts/release.sh 0.2.0 [--dry-run]
set -euo pipefail

version="${1:-}"
mode="${2:-}"
repository="LexWebDev/iCleaner"
address="https://github.com/$repository/releases/download/v$version"

cd "$(git rev-parse --show-toplevel)"
steps="scripts/release"
commit="$(git rev-parse HEAD)"
folder=".build/releases/$version"

fail() {
  echo "Стоп: $1" >&2
  exit 1
}

check_request() {
  [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "нужен номер версии, например 0.2.0"
  [[ -z "$mode" || "$mode" == "--dry-run" ]] || fail "непонятный параметр $mode"

  local project_version
  project_version="$(sed -n 's/^ *MARKETING_VERSION: *//p' project.yml)"
  [[ "$project_version" == "$version" ]] || fail "в project.yml указана версия $project_version, а не $version"
  "$steps/notes.sh" "$version" > /dev/null || fail "сначала опиши изменения"

  grep -qE '^ *UPDATE_PUBLIC_KEY: *[A-Za-z0-9+/]{43}=' project.yml || fail "в project.yml нет открытого ключа обновлений"

  [[ "$(git rev-parse -q --verify "refs/tags/v$version^{commit}")" != "$commit" ]] || return 0

  local last
  last="$(git tag -l 'v*' --sort=-v:refname | sed -n '1s/^v//p')"
  [[ "$last" != "$version" ]] || fail "версия $version уже выпущена"
  [[ "$(printf '%s\n' "$last" "$version" | sort -V | tail -1)" == "$version" ]] || fail "прошлая версия $last новее"
}

check_github() {
  gh auth status > /dev/null 2>&1 || fail "нет входа в GitHub, выполни gh auth login"
  git fetch --quiet origin || fail "GitHub недоступен"

  if git rev-parse -q --verify origin/main > /dev/null; then
    git merge-base --is-ancestor origin/main "$commit" || fail "на GitHub есть коммиты, которых нет здесь"
  fi
  if gh release view "v$version" --repo "$repository" > /dev/null 2>&1; then
    fail "версия $version уже выпущена на GitHub"
  fi
}

check_repository() {
  [[ "$(git rev-parse HEAD)" == "$commit" ]] || fail "пока шла сборка, появились новые коммиты"
  [[ "$(git branch --show-current)" == "main" ]] || fail "выпускать можно только из ветки main"
  [[ -z "$(git status --porcelain)" ]] || fail "есть несохранённые изменения"
}

run_tests() {
  swiftlint lint --strict --quiet
  swift test --quiet --package-path Packages/iCleanerCore
  xcodegen --quiet
  xcodebuild -scheme iCleaner -derivedDataPath .build/tests -quiet test
  scripts/check-translations.sh
}

build_release() {
  [[ ! -e "$folder" ]] || mv "$folder" "$(mktemp -d)/"
  mkdir -p "$folder"

  "$steps/build-app.sh" "$folder/app"
  "$steps/make-dmg.sh" "$folder/app/iCleaner.app" "$folder/publish/iCleaner-$version.dmg"
  "$steps/notes.sh" "$version" > "$folder/publish/iCleaner-$version.txt"
  "$steps/make-feed.sh" "$folder/publish" "$address"
}

show_release() {
  echo
  echo "Версия $version для $repository:"
  (cd "$folder/publish" && du -h -- *)
  echo
  cat "$folder/publish/iCleaner-$version.txt"
}

publish() {
  local page="$folder/page.md"
  sed -e 's/^## en$/## English/; s/^## uk$/## Українська/; s/^## ru$/## Русский/' \
    "$folder/publish/iCleaner-$version.txt" > "$page"
  cat "$steps/install.md" >> "$page"

  # Метка могла остаться от попытки, которая прервалась после неё.
  git rev-parse -q --verify "refs/tags/v$version" > /dev/null || git tag -a "v$version" -m "iCleaner $version" "$commit"
  git push --atomic origin main "v$version"
  gh release create "v$version" --repo "$repository" --verify-tag --title "iCleaner $version" \
    --notes-file "$page" \
    "$folder/publish/iCleaner-$version.dmg" "$folder/publish/appcast.xml"
}

check_request
if [[ "$mode" != "--dry-run" ]]; then
  check_repository
  check_github
fi
run_tests
build_release
show_release

if [[ "$mode" == "--dry-run" ]]; then
  echo "Это была проба, ничего не опубликовано."
  exit 0
fi

read -r -p "Опубликовать для всех? Напиши «да»: " answer
[[ "$answer" == "да" ]] || fail "ничего не опубликовано"
check_repository
publish
