import AppKit
import Observation

@MainActor
@Observable
final class AccessibilityManager {

    static let shared = AccessibilityManager()

    static let permissionDidChange = Notification.Name("AccessibilityPermissionDidChange")

    private(set) var isGranted: Bool = AXIsProcessTrusted() {
        didSet {
            guard isGranted != oldValue else { return }
            NotificationCenter.default.post(name: Self.permissionDidChange, object: self)
        }
    }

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
