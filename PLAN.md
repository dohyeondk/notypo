# Notypo maintenance plan

Protect the user's clipboard and selected text first. Then improve the proofreading experience and make releases easier to verify.

## High priority • Correctness

- [x] **1. Preserve the clipboard.** Restore the previous contents immediately after reading the selection. Take a fresh snapshot for Apply. Preserve all items and formats, respect newer copies, and leave the panel's explicit Copy action intact. [TextRewriter](Notypo/Controllers/TextRewriter.swift)
- [x] **2. Validate the replacement target.** Check the original app, focused field, and selection before applying a correction. If the target changed, offer Copy instead. [AppState](Notypo/Controllers/AppState.swift)
- [x] **3. Fix cancellation.** Cancel pending work on Discard and prevent canceled requests from starting inference or publishing results. [ProofreadView](Notypo/Views/ProofreadView.swift)
- [x] **4. Preserve quotation marks.** Distinguish model delimiters from quotes in the user's text. A live test stripped both quotes from `"Hello, world!"`. [ProofreadSession](Notypo/Controllers/ProofreadSession.swift)
- [x] **5. Handle whitespace-only selections.** Ignore blank selections before opening the panel or starting inference. Preserve surrounding whitespace on nonblank selections. [TextRewriter](Notypo/Controllers/TextRewriter.swift)
- [x] **6. Fix onboarding advancement.** Cancel delayed advancement when the user clicks Continue and recheck the current step and permissions before advancing. The delay can otherwise skip the Apple Intelligence check. [OnboardingViewModel](Notypo/Controllers/OnboardingViewModel.swift)

## Medium priority • Performance and usability

- [x] **7. Optimize diffs.** Skip identical inputs, cache results, and bound the time and memory spent on the quadratic longest common subsequence table on the main actor. [DiffSegment](Notypo/Model/DiffSegment.swift)
- [x] **8. Improve multilingual diffs.** Handle newlines, tabs, punctuation, and languages without space-separated words. [DiffSegment](Notypo/Model/DiffSegment.swift)
- [x] **9. Support long selections.** Allow scrolling past 20 lines and explain model context limits. [ProofreadView](Notypo/Views/ProofreadView.swift)
- [x] **10. Explain failures.** Show an actionable message and disable Apply when inference fails. [ProofreadSession](Notypo/Controllers/ProofreadSession.swift)
- [x] **11. Reduce idle polling.** Refresh permissions and model availability on relevant events or use longer intervals outside onboarding. [AccessibilityManager](Notypo/Controllers/AccessibilityManager.swift) and [ProofreadService](Notypo/Controllers/ProofreadService.swift)
- [x] **12. Replace fixed delays.** Review the 100 ms clipboard waits and 500 ms proofreading delay. Prefer completion signals where available. [TextRewriter](Notypo/Controllers/TextRewriter.swift) and [ProofreadView](Notypo/Views/ProofreadView.swift)
- [x] **13. Report launch-at-login failures.** Surface registration errors and synchronize the toggle with the system setting. [LaunchManager](Notypo/Controllers/LaunchManager.swift)
- [x] **14. Prevent overlapping sessions.** Ignore repeated shortcuts while reading a selection or showing the proofreading panel. Allow a new request after Discard or a successful Apply. [AppState](Notypo/Controllers/AppState.swift)

## Maintenance and CI

- [x] **15. Separate the live model evaluation.** Run the 100-attempt Apple Intelligence evaluation only when explicitly enabled. [LiveProofreadTests](NotypoTests/LiveProofreadTests.swift)
- [x] **16. Add regression tests.** Cover cancellation, whitespace, quotes, onboarding, clipboard restoration, and failed inference.
- [x] **17. Inject system and model dependencies.** Test AppState and ProofreadSession independently of shared state.
- [x] **18. Remove the unused permission notification.** Observe access through [AccessibilityManager](Notypo/Controllers/AccessibilityManager.swift).
- [x] **19. Track the app’s [Package.resolved](Notypo.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved).** Keep package versions consistent across builds.
- [x] **20. Align build settings.** Inherit Swift 6 and macOS 26.0 for both targets and use Xcode 27.3 for tests and releases. [Xcode project](Notypo.xcodeproj/project.pbxproj)
- [x] **21. Gate releases on tests.** Fail on DMG creation errors and verify the image and bundled app signature before publishing. [Release workflow](.github/workflows/release.yml)
- [x] **22. Document manual Apply.** Explain Apply, Discard, and the Copy fallback in the [README](README.md) and remove the auto-dismiss claim.

## Feature candidates

- Accept or reject individual corrections.
- Switch between original, corrected, and diff views.
- Offer custom proofreading presets for casual, professional, and academic writing.
- Position the panel near the selection.
- Offer optional automatic application for quick corrections.
- Check for updates in the app.
- Make panel font size configurable.
- Support a custom dictionary for names and technical terms.

## Proposed releases

| Version | Scope |
| --- | --- |
| 0.5.2 | Clipboard and replacement safety, cancellation, quotes, whitespace, and onboarding |
| 0.6.0 | Diff performance, multilingual text, long selections, and error handling |
| 0.6.1 | Dependency management, deterministic tests, CI, and documentation |
| 0.7.0 | Individual corrections, presets, and panel customization |
