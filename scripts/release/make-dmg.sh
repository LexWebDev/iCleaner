#!/bin/bash
# Делает образ с приложением и ярлыком «Программы».
# make-dmg.sh <iCleaner.app> <файл.dmg>
set -euo pipefail

app="$1"
image="$2"
scripts="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
volume="iCleaner"
# Finder запоминает фон вместе с местом диска, поэтому оформляем его там же, где он откроется у людей.
mount="/Volumes/$volume"

[[ ! -e "$mount" ]] || {
  echo "Диск $mount уже открыт. Извлеки его и повтори." >&2
  exit 1
}

mkdir -p "$(dirname "$image")"

cleanup() {
  hdiutil detach "$mount" -quiet 2>/dev/null || true
}
trap cleanup EXIT

mkdir -p "$work/content/.background"
ditto "$app" "$work/content/$(basename "$app")"
ln -s /Applications "$work/content/Applications"
swift "$scripts/dmg-background.swift" "$work/content/.background/background.png"

hdiutil create -quiet -volname "$volume" -srcfolder "$work/content" -fs HFS+ -format UDRW "$work/draft.dmg"
hdiutil attach -quiet -noautoopen "$work/draft.dmg"

osascript - "$mount" "$(basename "$app")" <<'APPLESCRIPT'
on run {mountPath, appName}
  set imageFolder to (POSIX file mountPath) as alias

  -- Finder открывает окно не сразу, и до этого любая команда ему отвечает ошибкой.
  repeat with attempt from 1 to 10
    try
      my arrange(imageFolder, mountPath, appName)
      return
    on error message number code
      if attempt is 10 then error message number code
      delay 1
    end try
  end repeat
end run

on arrange(imageFolder, mountPath, appName)
  tell application "Finder"
    open imageFolder
    delay 1
    set imageWindow to container window of imageFolder
    set current view of imageWindow to icon view
    set toolbar visible of imageWindow to false
    set statusbar visible of imageWindow to false
    set bounds of imageWindow to {200, 200, 840, 648}
    set viewOptions to icon view options of imageWindow
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 112
    set text size of viewOptions to 13
    set background picture of viewOptions to ((POSIX file (mountPath & "/.background/background.png")) as alias)
    set position of item appName of imageFolder to {170, 228}
    set position of item "Applications" of imageFolder to {470, 228}
    update imageFolder without registering applications
    delay 1
    close imageWindow
  end tell
end arrange
APPLESCRIPT

# Только после Finder: оформляя окно, он сбрасывает иконку диска.
cp "$app/Contents/Resources/AppIcon.icns" "$mount/.VolumeIcon.icns"
xcrun SetFile -a C "$mount"

if grep -rqF "$HOME" "$mount" || grep -qF "$(id -un)" "$mount/.DS_Store"; then
  echo "В образе осталось имя пользователя этого Mac." >&2
  exit 1
fi

sync
hdiutil detach "$mount" -quiet
hdiutil convert "$work/draft.dmg" -quiet -format ULFO -ov -o "$image"
hdiutil verify -quiet "$image"
