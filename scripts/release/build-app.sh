#!/bin/bash
# Собирает iCleaner для выпуска и подписывает его вместе с частями Sparkle.
# build-app.sh <папка для готового приложения> [НАСТРОЙКА=значение для xcodebuild ...]
set -euo pipefail

output="$1"
shift
root="$(git rev-parse --show-toplevel)"
derived="$root/.build/release"
identity="${SIGN_IDENTITY:-Apple Development}"
app="$output/iCleaner.app"

cd "$root"
xcodegen --quiet
xcodebuild -scheme iCleaner -configuration Release -derivedDataPath "$derived" -quiet build "$@"

mkdir -p "$output"
ditto "$derived/Build/Products/Release/iCleaner.app" "$app"

# Отладочные метки хранят пути к папкам этого Mac. Для разбора сбоев они остаются в .dSYM.
strip -S -x "$app/Contents/MacOS/iCleaner"

# Отметка времени Apple нужна, чтобы подпись жила дольше сертификата.
sign() {
  codesign --force --options runtime --timestamp --sign "$identity" "$@"
}

sparkle="$app/Contents/Frameworks/Sparkle.framework/Versions/B"
sign "$sparkle/XPCServices/Installer.xpc"
sign --preserve-metadata=entitlements "$sparkle/XPCServices/Downloader.xpc"
sign "$sparkle/Autoupdate"
sign "$sparkle/Updater.app"
sign "$app/Contents/Frameworks/Sparkle.framework"
sign --preserve-metadata=entitlements "$app"

codesign --verify --strict --deep "$app"

entitlements="$(codesign -d --entitlements - --xml "$app" 2>/dev/null)"

if [[ "$entitlements" == *get-task-allow* ]]; then
  echo "К этой сборке можно подключить отладчик, выпускать её нельзя." >&2
  exit 1
fi

if grep -rqF "$HOME" "$app"; then
  echo "В сборке остался путь к личной папке $HOME." >&2
  exit 1
fi
