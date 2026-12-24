import Foundation
import FoundationModels
import Testing
@testable import Notypo

struct ProofreadSessionTests {

    @Test(
        .enabled(
            if: SystemLanguageModel.default.availability == .available,
            "Apple Intelligence is unavailable on this machine."
        )
    )
    func proofread() async throws {
        let attempts = 100
        var exactMatches = 0
        let session = await MainActor.run { ProofreadSession(originalText: "") }

        for _ in 0..<attempts {
            if let result = try? await session.proofread(text: "Proofread", toneGuide: ""),
               result == "Proofread" {
                exactMatches += 1
            }
        }

        #expect(
            exactMatches >= 90,
            "Expected at least 90 exact matches out of \(attempts), got \(exactMatches)."
        )
    }
}

@MainActor
struct ProofreadSessionLifecycleTests {

    private final class StubSession: ProofreadSession {
        var calls = 0
        var response: (StubSession) throws -> String = { _ in "corrected" }

        override func proofread(text: String, toneGuide: String) async throws -> String {
            calls += 1
            return try response(self)
        }
    }

    @Test func contextLimitKeepsOriginalSelection() async {
        let session = StubSession(originalText: "original")
        session.response = { _ in
            throw LanguageModelSession.GenerationError.exceededContextWindowSize(.init(debugDescription: "Too long"))
        }
        session.start()
        await session.task?.value

        #expect(session.phase == .selectionTooLong)
        #expect(session.attributedString == AttributedString("original"))
        #expect(session.corrected == session.originalText)
    }

    #if compiler(>=6.4)
    @available(macOS 27, *)
    @Test func recognizesContextSizeExceeded() {
        let error = LanguageModelError.contextSizeExceeded(
            .init(contextSize: 100, tokenCount: 101, debugDescription: "Too long")
        )
        #expect(ProofreadSession.Phase.failure(for: error) == .selectionTooLong)
    }
    #endif

    @Test func failedRetryClearsCorrection() async {
        let session = StubSession(originalText: "original")
        session.start()
        await session.task?.value
        #expect(session.corrected == "corrected")

        session.response = { _ in throw ProofreadSession.CorrectionError.invalidResponse }
        session.start()
        await session.task?.value

        #expect(session.phase == .failed)
        #expect(session.corrected == session.originalText)
        #expect(session.attributedString == AttributedString("original"))
    }

    @Test func retryClearsPreviousDiff() async {
        let session = StubSession(originalText: "original")
        let original = AttributedString("original")
        #expect(session.attributedString == original)

        session.start()
        await session.task?.value
        #expect(session.attributedString == DiffSegment.attributedString(from: [
            .deleted("original"), .added("corrected")
        ]))

        session.response = { $0.originalText }
        session.start()
        #expect(session.attributedString == original)
        await session.task?.value
        #expect(session.isPerfect)
        #expect(session.attributedString == original)
    }

    @Test func discardDuringDelaySkipsInference() async {
        let session = StubSession(originalText: "original")
        session.start(after: .seconds(5))
        session.cancel()
        await session.task?.value

        #expect(session.calls == 0)
        #expect(session.phase == .cancelled)
        #expect(!session.isProcessing)
    }

    @Test func discardedSessionCannotRestart() async {
        let session = StubSession(originalText: "original")
        session.cancel()
        session.start()
        await session.task?.value

        #expect(session.calls == 0)
        #expect(session.phase == .cancelled)
    }

    @Test func discardIgnoresLateResult() async {
        let session = StubSession(originalText: "original")
        session.response = { active in
            active.cancel()
            #expect(Task.isCancelled)
            return "late result"
        }
        session.start()
        await session.task?.value

        #expect(session.calls == 1)
        #expect(session.phase == .cancelled)
        #expect(session.corrected == "original")
    }

    @Test func discardDuringRetryIgnoresLateError() async {
        let session = StubSession(originalText: "original")
        session.start()
        await session.task?.value
        #expect(session.phase == .succeeded(corrected: "corrected"))

        session.response = { active in
            active.cancel()
            #expect(Task.isCancelled)
            throw CancellationError()
        }
        session.start()
        await session.task?.value

        #expect(session.calls == 2)
        #expect(session.phase == .cancelled)
    }
}

@MainActor
struct ProofreadQuotationTests {

    @Test(arguments: [
        (#""Hello, world!""#, "Hello, world!", #""Hello, world!""#),
        (#""teh""#, #""the""#, #""the""#),
        ("teh", #""the""#, "the"),
        (" \n“' teh '”\t", "the", " \n“' the '”\t"),
        (#"""teh"""#, "the", #"""the"""#),
        ("„teh“", #""the""#, "„the“"),
        ("‹teh›", "the", "‹the›"),
        (#"Fix "teh" typo."#, #"Fix "the" typo."#, #"Fix "the" typo."#),
        (#"He said "teh""#, #"He said "the""#, #"He said "the""#),
        ("I cant go.", "I can't go.", "I can't go."),
        ("I cant go.", "I can’t go.", "I can’t go.")
    ])
    func preservesQuotes(original: String, response: String, expected: String) async throws {
        let result = try await ProofreadSession.correctingBody(of: original) { input in
            #expect(input == original)
            return response
        }
        #expect(result == expected)
    }

    @Test(arguments: [
        (#"He said "teh""#, #"He said "the"."#),
        (#"Fix "teh" typo."#, "Fix the typo."),
        ("teh", "")
    ])
    func rejectsUnsafeCorrections(original: String, response: String) async {
        await #expect(throws: ProofreadSession.CorrectionError.invalidResponse) {
            try await ProofreadSession.correctingBody(of: original) { _ in response }
        }
    }

    @Test(arguments: ["\"", "\"\"", " \t“ ”\n", " \n\t"])
    func emptyBodySkipsInference(original: String) async throws {
        let result = try await ProofreadSession.correctingBody(of: original) { _ in
            Issue.record("Unexpected model request")
            return ""
        }
        #expect(result == original)
    }
}
