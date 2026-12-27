# iCleaner

[Українська](README.uk.md) · [Русский](README.ru.md)

A small native macOS app that removes other apps together with the files they leave behind.

- **Remove.** Finds caches, settings, logs and helpers of an app. Files that other apps need are never ticked for you.
- **Clean.** Frees the space taken by caches and downloaded media, and keeps the app.
- **Put back.** Everything goes to the Trash and can be returned with one button while the result is on screen.
- **Update.** Tells you about a new version and installs it when you press the button.

Speaks Ukrainian, Russian and English.

## Install

You need macOS 27 and a Mac with an Apple chip.

1. Download the `.dmg` from the [latest release](https://github.com/LexWebDev/iCleaner/releases/latest), open it and drag iCleaner to Applications.
2. Open iCleaner. macOS will refuse the first time: press Done.
3. Open System Settings → Privacy & Security, scroll down and press Open Anyway.

iCleaner will ask for Full Disk Access: without it macOS hides some of the app folders.

## Build

You need Xcode 27.3, an Apple Development certificate and `brew install xcodegen swiftlint`. Put your own team into `DEVELOPMENT_TEAM` in `project.yml`.

```bash
git config core.hooksPath .githooks
xcodegen
xcodebuild -scheme iCleaner -derivedDataPath .build/xcode build
```

Tests:

```bash
swift test --package-path Packages/iCleanerCore
xcodebuild -scheme iCleaner -derivedDataPath .build/xcode test
```

See what would be found for an app without removing anything:

```bash
swift run --package-path Packages/iCleanerCore icleaner-dryrun figma
```

## Returning files later

After each removal a note about where every file went stays in `~/Library/Application Support/iCleaner/Journal`. If the way to the Trash was interrupted, the files wait next to it, in `Removed`.
