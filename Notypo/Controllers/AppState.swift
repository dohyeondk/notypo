import KeyboardShortcuts
import Observation
import SwiftUI

@MainActor
@Observable
final class AppState {

    var needsOnboarding: Bool {
        !AccessibilityManager.shared.isGranted || ProofreadService.shared.availability != .available
    }

    private(set) var currentSession: ProofreadSession?

    var isRunning: Bool {
        currentSession?.isProcessing == true
    }

    init() {
        start()
    }

    private func start() {
        AccessibilityManager.shared.startMonitoring()
        ProofreadService.shared.startMonitoring()

        KeyboardShortcuts.onKeyDown(for: .hotkey) { [weak self] in
            guard let self else { return }
            Task { @MainActor in await self.handleHotkey() }
        }
    }

    func handleHotkey() async {
        guard ProofreadService.shared.availability == .available else { return }
        let target = ReplacementTarget.current()
        guard let text = await TextRewriter.shared.readSelection() else { return }

        let session = ProofreadSession(originalText: text)
        currentSession = session

        session.onDiscard = { [weak self, weak session] in
            guard let self, self.currentSession === session else { return }
            self.currentSession = nil
        }

        guard let target, target.text == text else { return }
        session.onApply = { [weak self, weak session] corrected in
            Task { @MainActor in
                guard let self, let session, self.currentSession === session else { return }
                let applied = await TextRewriter.shared.replaceSelection(with: corrected, at: target)
                guard self.currentSession === session else { return }
                if applied {
                    self.currentSession = nil
                } else {
                    session.onApply = nil
                }
            }
        }
    }
}
