# Contributing

## Setup

1. To match CI, use **Xcode 27.3** (Swift 6.4) on macOS 26.6 or later. The app and tests target macOS 26.0. Enable **Apple Intelligence** in System Settings to proofread text or run the live evaluation.
2. Clone the repo and open `Notypo.xcodeproj` — dependencies resolve automatically
3. Build and run (`Cmd+R`), then grant Accessibility permission when prompted

### Code signing

You don't need signing certificates to develop locally. In the Notypo target's **Signing & Capabilities** tab, set **Signing Certificate** to **Sign to Run Locally**.

## Tests

Run the unit tests with `Cmd+U`. The default suite and CI skip the live Apple Intelligence evaluation.

To run only the live evaluation, use the following command from the repository root. It uses the same unsigned build as CI and skips package plug-in validation, so run it only on a trusted checkout.

```sh
TEST_RUNNER_NOTYPO_LIVE_TESTS=1 xcodebuild test \
  -project Notypo.xcodeproj -scheme Notypo -destination 'platform=macOS' \
  -only-testing:NotypoTests/LiveProofreadTests \
  -skipPackagePluginValidation CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=NO
```

The evaluation checks that at least 90 of 100 responses preserve the word “Proofread” exactly. It skips if the model is unavailable.

## Code Style

Follow the [Swift API Design Guidelines](https://www.swift.org/documentation/api-design-guidelines/). The project uses [SwiftLint](https://github.com/realm/SwiftLint) — make sure there are no warnings before submitting a PR.

## Submitting Changes

1. Fork the repo and branch from `main`
2. Make sure the project builds and tests pass (`Cmd+U`)
3. Open a PR with a clear description of what changed and why

For bugs, include steps to reproduce. For features, describe the use case.

## License

Contributions are licensed under [MIT](LICENSE).
