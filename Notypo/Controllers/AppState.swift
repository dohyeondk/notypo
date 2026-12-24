import KeyboardShortcuts
import Observation
import SwiftUI

@MainActor
@Observable
final class AppState {

    var needsOnboarding: Bool {
        !AccessibilityManager.shared.isGranted || ProofreadService.shared.availability != .available
    }

    private var isReadingSelection = false
    private(set) var currentSession: ProofreadSession? {
        didSet { oldValue?.cancel() }
    }

    var canStartProofreading: Bool {
        !isReadingSelection && currentSession == nil
    }

    var isRunning: Bool {
        isReadingSelection || currentSession?.isProcessing == true
    }

    init() {
        KeyboardShortcuts.onKeyDown(for: .hotkey) { [weak self] in
            guard let self else { return }
            Task { @MainActor in await self.handleHotkey() }
        }
    }

    func handleHotkey() async {
        guard canStartProofreading else { return }
        AccessibilityManager.shared.refresh()
        guard !needsOnboarding else { return }

        isReadingSelection = true
        defer { isReadingSelection = false }
        let target = ReplacementTarget.current()
        guard let text = await TextRewriter.shared.readSelection() else { return }

        let session = ProofreadSession(originalText: text)
        currentSession = session

        session.onDismiss = { [weak self, weak session] in
            guard let self, self.currentSession === session else { return }
            self.currentSession = nil
        }

        guard let target, target.text == text else { return }
        session.onApply = { [weak self, weak session] corrected in
            guard let session, self?.currentSession === session else { return }
            if await TextRewriter.shared.replaceSelection(with: corrected, at: target) {
                session.onDismiss?()
            } else {
                session.onApply = nil
            }
        }
    }
}
