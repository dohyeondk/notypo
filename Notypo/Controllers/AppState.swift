import KeyboardShortcuts
import Observation

@MainActor
@Observable
final class AppState {

    struct Dependencies {
        let refreshPermissions: @MainActor () -> Void
        let needsOnboarding: @MainActor () -> Bool
        let currentTarget: @MainActor () -> ReplacementTarget?
        let readSelection: @MainActor () async -> String?
        let replaceSelection: @MainActor (String, ReplacementTarget) async -> Bool
        let makeSession: @MainActor (String) -> ProofreadSession
    }

    private let dependencies: Dependencies
    var needsOnboarding: Bool { dependencies.needsOnboarding() }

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

    init(dependencies: Dependencies) {
        self.dependencies = dependencies
    }

    convenience init() {
        self.init(dependencies: Dependencies(
            refreshPermissions: AccessibilityManager.shared.refresh,
            needsOnboarding: {
                !AccessibilityManager.shared.isGranted || ProofreadService.shared.availability != .available
            },
            currentTarget: ReplacementTarget.current,
            readSelection: TextRewriter.shared.readSelection,
            replaceSelection: { await TextRewriter.shared.replaceSelection(with: $0, at: $1) },
            makeSession: { ProofreadSession(originalText: $0) }
        ))
        KeyboardShortcuts.onKeyDown(for: .hotkey) { [weak self] in
            guard let self else { return }
            Task { @MainActor in await self.handleHotkey() }
        }
    }

    func handleHotkey() async {
        guard canStartProofreading else { return }
        dependencies.refreshPermissions()
        guard !needsOnboarding else { return }

        isReadingSelection = true
        defer { isReadingSelection = false }
        let target = dependencies.currentTarget()
        guard let text = await dependencies.readSelection() else { return }

        let session = dependencies.makeSession(text)
        currentSession = session

        session.onDismiss = { [weak self, weak session] in
            guard let self, self.currentSession === session else { return }
            self.currentSession = nil
        }

        guard let target, target.text == text else { return }
        session.onApply = { [weak self, weak session] corrected in
            guard let self, let session, self.currentSession === session else { return }
            if await self.dependencies.replaceSelection(corrected, target) {
                session.onDismiss?()
            } else {
                session.onApply = nil
            }
        }
    }
}
