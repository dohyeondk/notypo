import AppKit
import Observation

@MainActor
@Observable
final class AccessibilityManager {

    static let shared = AccessibilityManager()

    private(set) var isGranted = AXIsProcessTrusted()

    func refresh() {
        isGranted = AXIsProcessTrusted()
    }

    func monitorPermission() async {
        while !Task.isCancelled {
            refresh()
            try? await Task.sleep(for: .seconds(1))
        }
    }

    func requestPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }
}
