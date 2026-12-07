<p align="center">
  <a href="https://github.com/hugonote/mcpelauncher-swift/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/hugonote/mcpelauncher-swift?label=release&color=blue"></a>
  <img alt="macOS 15+" src="https://img.shields.io/badge/macOS-15%2B-555555">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/arch-Apple%20Silicon-8A63D2">
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-2EA44F"></a>
</p>

<h1 align="center">Minecraft Bedrock Launcher</h1>

<p align="center">
  Native SwiftUI launcher for Minecraft: Bedrock Edition on macOS.
</p>

<p align="center">
  <img
    src="Resources/readme-screenshot.png"
    alt="Minecraft Bedrock Launcher screenshot"
    width="640"
  >
</p>

## Overview

Minecraft Bedrock Launcher is an unofficial native macOS app built with Swift
and SwiftUI.

> [!NOTE]
> Minecraft: Bedrock Edition runs on the `mcpelauncher` runtime. This project provides the native macOS launcher and its integration with that runtime. Issues caused by the upstream runtime should be reported to [`mcpelauncher`](https://github.com/minecraft-linux/mcpelauncher-manifest). Launcher and integration issues belong here.

macOS 15 or newer and Apple Silicon are required.

## Installation

### GitHub Releases

Download the latest DMG from
[GitHub Releases](https://github.com/hugonote/mcpelauncher-swift/releases/latest).

### 🍺 Homebrew

```sh
brew install --cask hugonote/tap/mcpelauncher-swift
```

> [!WARNING]
> Release builds are not notarized. If macOS blocks the app, open System
> Settings, go to Privacy & Security, scroll down, and allow
> `Minecraft Bedrock Launcher` from there. You only need to do this once.

## Features

- Native SwiftUI launcher window for macOS.
- Google Play sign-in through WebKit.
- Store Google Play credentials in the macOS Keychain.
- Version lookup and APK/split APK download through native Swift Google Play code.
- Runtime download/update and compatibility patch setup.
- Minecraft and runtime version selection, with several Minecraft versions installed side by side.
- Native mod management: install `arm64-v8a` mods from `mcpelauncher-moddb` or from `.so`/`.zip` files and switch them on or off.
- World backups as `.mcworld` files, by hand or automatically before Minecraft starts, with restore.
- World manager in Settings: export, import and delete worlds, and delete all backups of a world.
- Pack manager in Settings: import and delete resource packs, behavior packs, skin packs and world templates.
- Minecraft content import for `.mcpack`, `.mcaddon`, `.mcworld`, and `.mctemplate`.
- Touch Bar controls on supported MacBook Pro models.

The launcher code is MIT licensed. Upstream components keep their own licenses.

## Build

Requirements:

- macOS 15.6 or newer
- Xcode 26 or newer

Run tests:

```sh
swift test
```

Build the release `.app` bundle:

```sh
Scripts/build-app-bundle.sh
```

Build the release DMG:

```sh
Scripts/build-dmg.sh
```

The bundle script builds the launcher, helper executables, Sparkle framework,
and app resources.

Useful release-time variables:

- `APP_VERSION=0.1.0`
- `CODESIGN_IDENTITY="Developer ID Application: ..."`
- `SPARKLE_FEED_URL=https://.../appcast.xml`
- `SPARKLE_PUBLIC_ED_KEY=...`
- `NOTARY_PROFILE=...`

## Credits

- Runtime: [`minecraft-linux/mcpelauncher-manifest`](https://github.com/minecraft-linux/mcpelauncher-manifest), GPL-3.0
- Compatibility patches and mod list: [`minecraft-linux/mcpelauncher-moddb`](https://github.com/minecraft-linux/mcpelauncher-moddb)
- Minecraft version list: [`minecraft-linux/mcpelauncher-versiondb`](https://github.com/minecraft-linux/mcpelauncher-versiondb)
- Protobuf runtime: [`swift-protobuf`](https://github.com/apple/swift-protobuf), Apache-2.0
- Updates: [`Sparkle`](https://github.com/sparkle-project/Sparkle), MIT-style license

Minecraft Bedrock Launcher is not affiliated with Mojang, Microsoft, Google, or
the `minecraft-linux` maintainers.
