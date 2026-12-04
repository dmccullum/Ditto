<p align="center"><img src="docs/images/icon.png" alt="Ditto app icon" width="160"></p>

<h1 align="center">Ditto</h1>

Ditto keeps the text you paste all the time (hashtags, links, bios, email replies, templates) in one place on your Mac and iPhone. Sort snippets into color-coded categories, click one to copy it, and search from the menu bar.

<p align="center"><img src="docs/images/screenshot.png" alt="Ditto on Mac and iPhone: color-coded snippet cards grouped by category" width="700"></p>

## What it does

- **Click to copy**: snippets are cards; click one and it's on your clipboard.
- **Categories**: give each category its own color and icon. Group the grid by category or date added, and collapse sections you don't need.
- **Menu bar search** (Mac): click the Ditto icon for instant search-and-copy from anywhere. Copy text elsewhere and paste it into Ditto to start a new snippet.
- **Frequent and pinned**: the snippets you copy most rise to the top, and you can pin the ones you always want close.
- **Share links**: copy a `ditto://` link for a snippet or a whole category. Anyone who opens it adds those snippets to their library. Re-opening a link is safe: Ditto merges by name and skips duplicates.
- **Import and export**: back up or move your whole library as a JSON file.
- **Shortcuts and Spotlight**: copy and create snippets with App Intents, and find snippets from Spotlight.
- **Native on both platforms**: SwiftUI and SwiftData, with zoomable cards on Mac and a category rail on iPhone.

## Requirements

- macOS 26 or later
- iOS 26 or later
- Xcode 26 to build

## Download

The Mac app is a disk image: [latest.dmg](https://apps.danielm.cc/ditto/latest.dmg). Open it and move Ditto to Applications. The iPhone app ships as source.

## Build from source

The easiest route on a Mac is to double-click **Build Ditto.command** in Finder. It builds an ad-hoc signed Release build (no Apple account needed), installs it to `/Applications`, and launches it.

To build in Xcode instead:

```sh
open Ditto.xcodeproj
```

Pick the `Ditto` scheme for the Mac app or the iOS scheme for iPhone, then choose your own team under *Signing & Capabilities*. The iOS simulator works without a team. To run on a real iPhone, also change the bundle ID (`com.danielmccullum.ditto.ios`) to one of your own.

iCloud sync uses the container `iCloud.com.danielmccullum.ditto`, which only the maker's team can sign for. With your own team, remove the iCloud capability, or point it at your own container in `Ditto/Ditto.entitlements`, `Config/DittoiOS.entitlements` and `CloudSync.containerIdentifier`. Without the iCloud entitlement, Ditto keeps the library on the device.

## Releasing

Mac releases are Developer ID–signed, notarized DMGs that update through Sparkle 2 from `https://apps.danielm.cc/ditto/appcast.xml`.

The releasing Mac needs:

- the Developer ID Application certificate for team 6RTKH54L72, and an Xcode account that can create its provisioning profiles (the app embeds a Developer ID profile for iCloud)
- a `notarytool` keychain profile named `notary`
- the Sparkle EdDSA private key in the login keychain, matching `SUPublicEDKey` in `Ditto/Info.plist`
- `wrangler` signed in to the Cloudflare account that owns the `danielm-apps` R2 bucket
- DMKit checked out next to this repo

To release:

1. Set `MARKETING_VERSION` (X.Y.Z) for the `Ditto` and `DittoWidgets` targets.
2. Add a `## X.Y.Z` section to the top of [RELEASE_NOTES.md](RELEASE_NOTES.md). It becomes the notes in the update window.
3. If the data model changed, deploy the CloudKit schema to Production first: [CloudKit Console](https://icloud.developer.apple.com/dashboard) › iCloud.com.danielmccullum.ditto › Schema › Deploy Schema Changes. Released builds sync in the Production environment.
4. Commit, then run `scripts/release.sh` from a clean working tree.

`release.sh` raises the build number by 1 and commits it, then archives and exports `Ditto.app` into `dist/` with [scripts/ExportOptions.plist](scripts/ExportOptions.plist). It hands the app to `../DMKit/tools/release-app.sh`, which notarizes and staples `dist/Ditto-X.Y.Z.dmg`, signs it for Sparkle, adds an appcast item with the release notes, and uploads the DMG (also as `ditto/latest.dmg`) and the appcast. Last, `release.sh` tags the build commit `vX.Y.Z`. It never pushes. `PUBLISH=0 scripts/release.sh` builds and notarizes without uploading.

## Import links

Ditto registers a `ditto://` URL scheme:

- `ditto://add?content=…&title=…&category=…` adds a single snippet.
- `ditto://import?data=…` adds a bundle of snippets and/or whole categories.

See [docs/ditto-link-prompt.md](docs/ditto-link-prompt.md) for a prompt that makes any LLM generate these links, and [.claude/skills/ditto-import-spec](.claude/skills/ditto-import-spec) for the full format.

## License

Copyright (c) 2026 Daniel McCullum.

Ditto is free software: you can redistribute it and/or modify it under the terms of the [GNU General Public License](LICENSE) as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. It is distributed in the hope that it will be useful, but without any warranty; see the license for details.
