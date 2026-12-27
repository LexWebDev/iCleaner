<div align="center">

<img src=".github/images/en-cover.jpg" alt="iCleaner removes Mac apps with everything they leave behind">

**English** · [Українська](README.uk.md) · [Русский](README.ru.md)

[![Release](https://img.shields.io/github/v/release/LexWebDev/iCleaner?style=flat-square&color=1c8a78)](https://github.com/LexWebDev/iCleaner/releases/latest)
[![CI](https://img.shields.io/github/actions/workflow/status/LexWebDev/iCleaner/ci.yml?branch=main&style=flat-square&label=tests)](https://github.com/LexWebDev/iCleaner/actions/workflows/ci.yml)
![macOS 27+](https://img.shields.io/badge/macOS-27%2B-1b6a9c?style=flat-square&logo=apple)
![Swift 6](https://img.shields.io/badge/Swift-6-e8734a?style=flat-square&logo=swift&logoColor=white)

Dragging an app to the Trash leaves its caches, settings, logs and helpers behind.<br>iCleaner finds them, shows what each one is, and takes them away together with the app.

### [Download](https://github.com/LexWebDev/iCleaner/releases/latest)

</div>

## Remove an app completely

Everything the app has left on the disk is on one page, sorted by meaning and with sizes. Whatever iCleaner is not sure about stays unticked, and files that other apps need are marked.

<img src=".github/images/en-remove.jpg" alt="Remove an app completely">

## Or only clean it

Keep the app and free the space taken by its caches, logs and downloaded media. Your sign-in and settings stay where they are.

<img src=".github/images/en-clean.jpg" alt="Or only clean it">

## Change your mind

Files go to the Trash, never past it. While the result is on screen, one button puts everything back in its place.

<img src=".github/images/en-result.jpg" alt="Change your mind">

## Also inside

- **Two themes:** Deep Water and Graphite with Copper.
- **Three languages:** Ukrainian, Russian and English.
- **Updates itself:** tells you about a new version and installs it when you press the button. Every update is signed.
- **Private:** no accounts and no analytics. The only thing it asks the internet for is its own updates.
- **Native:** written in Swift and SwiftUI, a download of about 3 MB.

<img src=".github/images/en-graphite.jpg" alt="Graphite with Copper">

## Install

You need macOS 27 and a Mac with an Apple chip.

1. Download the `.dmg` from the [latest release](https://github.com/LexWebDev/iCleaner/releases/latest), open it and drag iCleaner to Applications.
2. Open iCleaner. macOS will refuse the first time: press Done.
3. Open System Settings → Privacy & Security, scroll down and press Open Anyway.

iCleaner will ask for Full Disk Access: without it macOS hides some of the app folders.

## Returning files later

After each removal a note about where every file went stays in `~/Library/Application Support/iCleaner/Journal`. If the way to the Trash was interrupted, the files wait next to it, in `Removed`.

## Support the project

iCleaner is free. If it gave you back a few gigabytes, put a ⭐ on the repository: it helps other people find it. Found a mistake or miss something? [Open an issue](https://github.com/LexWebDev/iCleaner/issues/new).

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
