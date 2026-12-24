import AppKit

@MainActor
final class TextRewriter {

    static let shared = TextRewriter(pasteboard: .general, sendCommand: simulateCommand)

    enum Command: CGKeyCode {
        case copy = 0x08
        case paste = 0x09
    }

    private let pasteboard: NSPasteboard
    private let sendCommand: @MainActor (Command) -> Void
    private var isUsingPasteboard = false

    init(pasteboard: NSPasteboard, sendCommand: @escaping @MainActor (Command) -> Void) {
        self.pasteboard = pasteboard
        self.sendCommand = sendCommand
    }

    func readSelection() async -> String? {
        guard !isUsingPasteboard, !Task.isCancelled else { return nil }
        isUsingPasteboard = true
        defer { isUsingPasteboard = false }

        guard let snapshot = snapshotItems() else { return nil }

        sendCommand(.copy)
        await waitForCommand()

        // No change means Copy failed. Multiple changes may include a newer user copy.
        let copyCount = snapshot.changeCount + 1
        guard pasteboard.changeCount == copyCount else { return nil }
        defer { restore(snapshot.items, ifUnchangedSince: copyCount) }
        guard !Task.isCancelled else { return nil }
        return pasteboard.string(forType: .string)
    }

    func replaceSelection(with text: String) async {
        guard !isUsingPasteboard, !Task.isCancelled else { return }
        isUsingPasteboard = true
        defer { isUsingPasteboard = false }

        // The user may have copied something else while reviewing the correction.
        guard let snapshot = snapshotItems() else { return }

        let pasteCount = pasteboard.prepareForNewContents(with: .currentHostOnly)
        defer { restore(snapshot.items, ifUnchangedSince: pasteCount) }
        guard pasteboard.setString(text, forType: .string), pasteboard.changeCount == pasteCount else { return }

        sendCommand(.paste)
        await waitForCommand()
    }

    // Items returned by AppKit become invalid when the pasteboard changes ownership.
    // Materialize every representation before sending Copy or clearing the pasteboard.
    private func snapshotItems() -> (changeCount: Int, items: [NSPasteboardItem])? {
        let count = pasteboard.changeCount
        guard let items = pasteboard.pasteboardItems else { return nil }
        var snapshot: [NSPasteboardItem] = []
        for item in items {
            let clone = NSPasteboardItem()
            for type in item.types {
                guard let data = item.data(forType: type), clone.setData(data, forType: type) else { return nil }
            }
            snapshot.append(clone)
        }
        guard pasteboard.changeCount == count else { return nil }
        return (count, snapshot)
    }

    private func restore(_ snapshot: [NSPasteboardItem], ifUnchangedSince count: Int) {
        guard pasteboard.changeCount == count else { return }
        pasteboard.clearContents()
        if !snapshot.isEmpty {
            pasteboard.writeObjects(snapshot)
        }
    }

    private func waitForCommand() async {
        // Once posted, the keystroke still needs time to reach the other app even if our task is canceled.
        await withCheckedContinuation { continuation in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                continuation.resume()
            }
        }
    }

    private static func simulateCommand(_ command: Command) {
        let source = CGEventSource(stateID: .hidSystemState)

        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: command.rawValue, keyDown: true)
        keyDown?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)

        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: command.rawValue, keyDown: false)
        keyUp?.flags = .maskCommand
        keyUp?.post(tap: .cghidEventTap)
    }
}
