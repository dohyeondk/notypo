import Foundation
import FoundationModels
import Testing
@testable import Notypo

@MainActor
struct ProofreadSessionLifecycleTests {

    private func makeSession(responses: String...) -> ProofreadSession {
        var replies = responses.makeIterator()
        return ProofreadSession(originalText: "original") { _ in
            let reply = replies.next()
            return try #require(reply)
        }
    }

    @Test func contextLimitKeepsOriginalSelection() async {
        let session = ProofreadSession(originalText: "original") { _ in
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

    @Test func retryRecoversFromFailedInference() async {
        let session = makeSession(responses: "", "corrected")
        session.start()
        await session.task?.value

        #expect(session.phase == .failed)
        #expect(!session.isPerfect)
        #expect(session.corrected == session.originalText)

        session.start()
        await session.task?.value
        #expect(session.phase == .succeeded(corrected: "corrected"))
    }

    @Test func failedRetryClearsCorrection() async {
        let session = makeSession(responses: "corrected", "")
        session.start()
        await session.task?.value
        #expect(session.corrected == "corrected")

        session.start()
        await session.task?.value

        #expect(session.phase == .failed)
        #expect(session.corrected == session.originalText)
        #expect(session.attributedString == AttributedString("original"))
    }

    @Test func retryClearsPreviousDiff() async {
        let session = makeSession(responses: "corrected", "original")
        let original = AttributedString("original")
        #expect(session.attributedString == original)

        session.start()
        await session.task?.value
        #expect(session.attributedString == DiffSegment.attributedString(from: [
            .deleted("original"), .added("corrected")
        ]))

        session.start()
        #expect(session.attributedString == original)
        await session.task?.value
        #expect(session.isPerfect)
        #expect(session.attributedString == original)
    }

    @Test func immediateDiscardSkipsInference() async {
        let session = makeSession()
        session.start()
        session.cancel()
        await session.task?.value

        #expect(session.phase == .cancelled)
        #expect(!session.isProcessing)
    }

    @Test func discardedSessionCannotRestart() async {
        let session = makeSession()
        session.cancel()
        session.start()
        await session.task?.value

        #expect(session.phase == .cancelled)
    }

    @Test func discardIgnoresLateResult() async {
        var calls = 0
        weak var active: ProofreadSession?
        let session = ProofreadSession(originalText: "original") { _ in
            calls += 1
            active?.cancel()
            #expect(Task.isCancelled)
            return "late result"
        }
        active = session
        session.start()
        await session.task?.value

        #expect(calls == 1)
        #expect(session.phase == .cancelled)
        #expect(session.corrected == "original")
    }

    @Test func discardDuringRetryIgnoresLateError() async {
        var calls = 0
        weak var active: ProofreadSession?
        let session = ProofreadSession(originalText: "original") { _ in
            calls += 1
            if calls == 1 { return "corrected" }
            active?.cancel()
            #expect(Task.isCancelled)
            throw CancellationError()
        }
        active = session
        session.start()
        await session.task?.value
        #expect(session.phase == .succeeded(corrected: "corrected"))

        session.start()
        await session.task?.value

        #expect(calls == 2)
        #expect(session.phase == .cancelled)
    }
}

@MainActor
struct ProofreadQuotationTests {

    @Test(arguments: [
        (#""Hello, world!""#, "Hello, world!", #""Hello, world!""#),
        (#""teh""#, #""the""#, #""the""#),
        ("teh", #""the""#, "the"),
        ("\t\u{00A0}teh\r\n", " the\n", "\t\u{00A0}the\r\n"),
        (" 「teh」\n", "“the”", " 「the」\n"),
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
        let session = ProofreadSession(originalText: original) { input in
            #expect(input == original)
            return response
        }
        #expect(try await session.proofread() == expected)
    }

    @Test(arguments: [
        (#"He said "teh""#, #"He said "the"."#),
        (#"Fix "teh" typo."#, "Fix the typo."),
        ("Fix “teh” typo.", "Fix ‘the’ typo."),
        ("teh", " \t“ ”\n"),
        ("teh", "")
    ])
    func rejectsUnsafeCorrections(original: String, response: String) async {
        let session = ProofreadSession(originalText: original) { _ in response }
        await #expect(throws: ProofreadSession.CorrectionError.invalidResponse) {
            try await session.proofread()
        }
    }

    @Test(arguments: ["\"", "\"\"", " \t“ ”\n", " \n\t"])
    func emptyBodySkipsInference(original: String) async throws {
        let session = ProofreadSession(originalText: original) { _ in
            Issue.record("Unexpected model request")
            return ""
        }
        #expect(try await session.proofread() == original)
    }
}
