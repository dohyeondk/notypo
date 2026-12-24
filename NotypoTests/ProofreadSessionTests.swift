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
struct ProofreadCancellationTests {

    private final class StubSession: ProofreadSession {
        var calls = 0
        var response: (StubSession) throws -> String = { _ in "corrected" }

        override func proofread(text: String, toneGuide: String) async throws -> String {
            calls += 1
            return try response(self)
        }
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

    private final class StubSession: ProofreadSession {
        var response = ""
        var requestedText: String?

        override func requestCorrection(text: String, toneGuide: String) async throws -> String {
            requestedText = text
            return response
        }
    }

    @Test(arguments: [
        (#""Hello, world!""#, "Hello, world!", "Hello, world!", #""Hello, world!""#),
        (#""teh""#, "teh", #""the""#, #""the""#),
        ("teh", "teh", #""the""#, "the"),
        (" \n“' teh '”\t", "teh", "the", " \n“' the '”\t"),
        (#"""teh"""#, "teh", "the", #"""the"""#),
        (#"Fix "teh" typo."#, #"Fix "teh" typo."#, #"Fix "the" typo."#, #"Fix "the" typo."#)
    ])
    func preservesQuotes(original: String, body: String, response: String, expected: String) async {
        let session = StubSession(originalText: original)
        session.response = response
        session.start()
        await session.task?.value

        #expect(session.requestedText == body)
        #expect(session.phase == .succeeded(corrected: expected))
    }

    @Test(arguments: ["\"", "\"\"", " \t“ ”\n"])
    func quotesWithoutTextSkipInference(original: String) async {
        let session = StubSession(originalText: original)
        session.start()
        await session.task?.value

        #expect(session.requestedText == nil)
        #expect(session.isPerfect)
    }
}
