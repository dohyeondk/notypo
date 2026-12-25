# Notypo

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![macOS 26+](https://img.shields.io/badge/macOS-26%2B-black?logo=apple)](https://developer.apple.com/macos/)

Notypo is a macOS menu bar app that proofreads selected text using Apple Intelligence. Review suggested edits in a floating panel before applying them.

<p align="center">
  <img src="screenshot.png" alt="Notypo proofreading demo" width="600">
</p>

## Download

Grab the latest DMG from [GitHub Releases](https://github.com/dohyeondk/notypo/releases/latest).

## Features

- **Global keyboard shortcut** — trigger proofreading from any app (default: `⌃Space`, customizable)
- **Floating diff panel** — shows deletions in pink with strikethrough and additions in mint
- **In-place correction** — choose **Apply** to replace the original selection, or **Discard** to leave it unchanged
- **Tone guide** — optionally steer corrections toward a specific tone (e.g. casual, formal)

## Requirements

- macOS 26.0+
- Apple Intelligence enabled
- Accessibility permission granted

## Getting Started

### For users

1. Download the DMG from [Releases](https://github.com/dohyeondk/notypo/releases/latest)
2. Drag **Notypo** into Applications
3. Grant Accessibility permission when prompted
4. Ensure Apple Intelligence is enabled in System Settings
5. Select text in any app and press `⌃Space`
6. Review the suggestions, then press `Return` to **Apply** or `Esc` to **Discard**

If Notypo can’t verify the original selection, use **Copy** (`⌘C`) and paste the corrected text manually.

### For contributors

See [CONTRIBUTING.md](CONTRIBUTING.md) for dev setup, code style, and PR guidelines.

## Tech Stack

- Swift 6 / SwiftUI
- [FoundationModels](https://developer.apple.com/documentation/foundationmodels) (on-device LLM)
- [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts) for global hotkey registration

## Releasing

Push a version tag to trigger the release pipeline:

```bash
git tag v0.3.0
git push origin v0.3.0
```

GitHub Actions runs the tests, builds and signs the app, verifies the DMG and app signature, and publishes the notarized DMG as a GitHub Release.

## License

[MIT](LICENSE)
