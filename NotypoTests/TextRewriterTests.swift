import AppKit
import Testing
@testable import Notypo

@MainActor
struct TextRewriterTests {

    private func target(
        processID: pid_t = 101,
        field: AXUIElement = AXUIElementCreateApplication(101),
        location: Int = 2,
        text: String = "tyop"
    ) -> ReplacementTarget {
        let range = NSRange(location: location, length: text.utf16.count)
        return ReplacementTarget(processID: processID, field: field, range: range, text: text)
    }

    @Test func readingRestoresAllItemsAndFormatsBeforeReview() async throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let first = NSPasteboardItem()
        let second = NSPasteboardItem()
        let custom = NSPasteboard.PasteboardType("com.example.custom")
        let bytes = Data([0, 1, 2, 255])
        first.setString("original", forType: .string)
        first.setData(bytes, forType: custom)
        second.setString("second", forType: .string)
        try #require(board.writeObjects([first, second]))

        let paddedText = "\tselected text \n"
        let rewriter = TextRewriter(pasteboard: board) { command in
            #expect(command == .copy)
            board.clearContents()
            board.setString(paddedText, forType: .string)
        }

        let selection = await rewriter.readSelection()
        #expect(selection == paddedText)
        let items = try #require(board.pasteboardItems)
        #expect(items.map { $0.string(forType: .string) } == ["original", "second"])
        #expect(items.first?.data(forType: custom) == bytes)
    }

    @Test(arguments: ["", " ", " \n\t", "\r\n", "\u{00A0}\u{3000}"])
    func blankSelectionRestoresClipboard(text: String) async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("original", forType: .string)
        let rewriter = TextRewriter(pasteboard: board) { _ in
            board.clearContents()
            board.setString(text, forType: .string)
        }

        let selection = await rewriter.readSelection()
        #expect(selection == nil)
        #expect(board.string(forType: .string) == "original")
    }

    @Test func applyRestoresWhatWasCopiedDuringReview() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let original = target()
        var pastedText: String?
        let rewriter = TextRewriter(pasteboard: board) { command in
            switch command {
            case .copy:
                board.clearContents()
                board.setString("tyop", forType: .string)
            case .paste(let processID):
                #expect(processID == original.processID)
                pastedText = board.string(forType: .string)
            }
        }

        let selection = await rewriter.readSelection()
        #expect(selection == "tyop")
        #expect(board.pasteboardItems?.isEmpty == true)
        board.clearContents()
        board.setString("copied during review", forType: .string)
        let applied = await rewriter.replaceSelection(with: "typo", at: original, currentTarget: { original })
        #expect(applied)
        #expect(pastedText == "typo")
        #expect(board.string(forType: .string) == "copied during review")
    }

    @Test func cancellationAfterPostingCopyStillRestoresClipboard() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("original", forType: .string)
        let rewriter = TextRewriter(pasteboard: board) { _ in
            withUnsafeCurrentTask { $0?.cancel() }
            DispatchQueue.main.async {
                board.clearContents()
                board.setString("selected", forType: .string)
            }
        }

        let request = Task { await rewriter.readSelection() }
        let selection = await request.value
        #expect(request.isCancelled)
        #expect(selection == nil)
        #expect(board.string(forType: .string) == "original")
    }

    @Test func cancellationAfterPostingPasteStillRestoresClipboard() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("original", forType: .string)
        let original = target()
        let rewriter = TextRewriter(pasteboard: board) { command in
            #expect(command == .paste(original.processID))
            #expect(board.string(forType: .string) == "typo")
            withUnsafeCurrentTask { $0?.cancel() }
        }

        let request = Task {
            await rewriter.replaceSelection(with: "typo", at: original, currentTarget: { original })
        }
        let applied = await request.value
        #expect(applied)
        #expect(request.isCancelled)
        #expect(board.string(forType: .string) == "original")
    }

    @Test func overlappingRequestsCannotCaptureTemporaryClipboardContents() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("original", forType: .string)
        var commands: [TextRewriter.Command] = []
        let rewriter = TextRewriter(pasteboard: board) { command in
            commands.append(command)
            board.clearContents()
            DispatchQueue.main.async {
                board.setString("selected", forType: .string)
            }
        }

        async let first = rewriter.readSelection()
        async let second = rewriter.readSelection()
        let results = await [first, second]
        #expect(results.compactMap { $0 } == ["selected"])
        #expect(commands == [.copy])
        #expect(board.string(forType: .string) == "original")
    }

    @Test func failedCopyLeavesClipboardUntouched() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("original", forType: .string)
        let count = board.changeCount
        let rewriter = TextRewriter(pasteboard: board) { _ in }

        let selection = await rewriter.readSelection()
        #expect(selection == nil)
        #expect(board.changeCount == count)
        #expect(board.string(forType: .string) == "original")
    }

    @Test func nonTextCopyRestoresClipboard() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("original", forType: .string)
        let rewriter = TextRewriter(pasteboard: board) { _ in
            board.clearContents()
            board.setData(Data([1, 2]), forType: .init("com.example.custom"))
        }

        let selection = await rewriter.readSelection()
        #expect(selection == nil)
        #expect(board.string(forType: .string) == "original")
    }

    @Test func newerCopyWinsDuringSelectionCapture() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let rewriter = TextRewriter(pasteboard: board) { _ in
            board.clearContents()
            board.setString("selected", forType: .string)
            board.clearContents()
            board.setString("new copy", forType: .string)
        }

        let selection = await rewriter.readSelection()
        #expect(selection == nil)
        #expect(board.string(forType: .string) == "new copy")
    }

    @Test func newerCopyWinsDuringPaste() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("original", forType: .string)
        let original = target()
        let rewriter = TextRewriter(pasteboard: board) { _ in
            board.clearContents()
            board.setString("new copy", forType: .string)
        }

        let applied = await rewriter.replaceSelection(with: "corrected", at: original, currentTarget: { original })
        #expect(applied)
        #expect(board.string(forType: .string) == "new copy")
    }

    @Test func changedOrUnavailableTargetLeavesClipboardAndSelectionUntouched() async {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("clipboard", forType: .string)
        let count = board.changeCount
        let original = target()
        let changes: [ReplacementTarget?] = [
            target(processID: 202),
            target(field: AXUIElementCreateApplication(202)),
            target(location: 10),
            target(text: "edit"),
            nil
        ]

        let rewriter = TextRewriter(pasteboard: board) { _ in
            Issue.record("Unexpected paste into a changed or unavailable target")
        }
        for current in changes {
            let applied = await rewriter.replaceSelection(with: "typo", at: original, currentTarget: { current })
            #expect(!applied)
            #expect(board.changeCount == count)
            #expect(board.string(forType: .string) == "clipboard")
        }
    }
}
