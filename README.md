<img src="icon.svg" width="80" style="border-radius:18px">

Formerly Homeward and Sighting.

![version](https://img.shields.io/badge/version-v0.1.0-blue) ![license](https://img.shields.io/badge/license-MIT-green)

**Live:** https://sighting.jaybulb.com

**Terminal:** `swift build && ./.build/debug/sighting-tui` — see [tui/](tui/)

A pet goes missing. The neighbourhood should know in minutes, not days.

Sighting is a lost and found board for pets. Post a missing animal or one you've found, with a photo and where you last saw it. Everyone nearby sees it. Web, plus native apps for iOS, Android, macOS and Windows.

<img src="progress.svg" width="460">

## Screenshots

<img src="docs/screenshots/web.png" width="600">
<img src="docs/screenshots/mobile.png" width="200">

## Features

- Post lost or found, with photo and location
- Browse what's near you, nearest first
- Open a lost pet and see the found ones nearby that could be it, and the other way around
- Print a poster, or send it as a PDF
- Native apps from one Kotlin Multiplatform codebase in `kmp/`, SwiftUI in `ios/`
- Web on Cloudflare Pages

## Run

```sh
npm install && npm run dev
cd kmp && ./gradlew :composeApp:assembleDebug
```

## License

MIT 2026 Joshua Trommel

## Whitepaper

[Technical whitepaper](WHITEPAPER.md)

## Architecture

<img src="architecture.svg" width="600">
