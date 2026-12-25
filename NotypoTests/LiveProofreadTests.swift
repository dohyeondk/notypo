import Foundation
import FoundationModels
import Testing
@testable import Notypo

@MainActor
@Suite(.enabled(
    if: ProcessInfo.processInfo.environment["NOTYPO_LIVE_TESTS"] == "1",
    "Set NOTYPO_LIVE_TESTS=1 to run the live model evaluation."
))
struct LiveProofreadTests {
    @Test(.enabled(
        if: SystemLanguageModel.default.availability == .available,
        "Apple Intelligence is unavailable on this machine."
    ))
    func preservesCorrectText() async {
        let attempts = 100
        let text = "Proofread"
        let session = ProofreadSession(originalText: text) {
            try await ProofreadSession.modelResponse(to: $0, toneGuide: "")
        }
        var exactMatches = 0

        for _ in 0..<attempts {
            if let result = try? await session.proofread(), result == text {
                exactMatches += 1
            }
        }

        #expect(
            exactMatches >= 90,
            "Expected at least 90 exact matches out of \(attempts), got \(exactMatches)."
        )
    }
}
