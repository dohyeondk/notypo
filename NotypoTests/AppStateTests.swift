import AppKit
import Testing
@testable import Notypo

@MainActor
struct AppStateTests {

    @Test func missingPermissionStopsSelectionCapture() async {
        var needsOnboarding = false
        let state = AppState(dependencies: .init(
            refreshPermissions: { needsOnboarding = true },
            needsOnboarding: { needsOnboarding },
            currentTarget: { nil },
            readSelection: {
                Issue.record("Unexpected selection request")
                return nil
            },
            replaceSelection: { _, _ in false },
            makeSession: { ProofreadSession(originalText: $0) { $0 } }
        ))

        await state.handleHotkey()
        #expect(state.needsOnboarding)
        #expect(state.currentSession == nil)
        #expect(!state.isRunning)
    }

    @Test(arguments: [true, false])
    func applyClosesSessionOnlyOnSuccess(succeeds: Bool) async throws {
        let target = ReplacementTarget(
            processID: 101, field: AXUIElementCreateApplication(101),
            range: NSRange(location: 0, length: 3), text: "teh"
        )
        var selections = 0
        var pasted: String?
        let state = AppState(dependencies: .init(
            refreshPermissions: {},
            needsOnboarding: { false },
            currentTarget: { target },
            readSelection: {
                selections += 1
                return target.text
            },
            replaceSelection: { text, destination in
                #expect(destination == target)
                pasted = text
                return succeeds
            },
            makeSession: { ProofreadSession(originalText: $0) { _ in "the" } }
        ))

        await state.handleHotkey()
        let session = try #require(state.currentSession)
        session.start()
        await session.task?.value
        await state.handleHotkey()
        #expect(selections == 1)
        #expect(!state.canStartProofreading)

        let apply = try #require(session.onApply)
        await apply(session.corrected)
        #expect(pasted == "the")
        if !succeeds {
            #expect(state.currentSession === session)
            #expect(session.onApply == nil)
            session.onDismiss?()
        }
        #expect(session.phase == .cancelled)
        #expect(state.canStartProofreading)
    }
}
