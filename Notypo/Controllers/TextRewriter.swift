import AppKit

@MainActor
final class TextRewriter {

    static let shared = TextRewriter(pasteboard: .general, sendCommand: simulateCommand)

    enum Command: Equatable {
        case copy
        case paste(pid_t)
    }

    private let pasteboard: NSPasteboard
    private let currentTarget: @MainActor () -> ReplacementTarget?
    private let sendCommand: @MainActor (Command) -> Void
    private var isUsingPasteboard = false

    init(
        pasteboard: NSPasteboard,
        currentTarget: @escaping @MainActor () -> ReplacementTarget? = ReplacementTarget.current,
        sendCommand: @escaping @MainActor (Command) -> Void
    ) {
        self.currentTarget = currentTarget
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

        let copyCount = snapshot.changeCount + 1
        guard pasteboard.changeCount == copyCount else { return nil }
        defer { restore(snapshot.items, ifUnchangedSince: copyCount) }
        guard !Task.isCancelled else { return nil }
        return pasteboard.string(forType: .string)
    }

    func replaceSelection(with text: String, at target: ReplacementTarget) async -> Bool {
        guard !isUsingPasteboard, !Task.isCancelled else { return false }
        isUsingPasteboard = true
        defer { isUsingPasteboard = false }

        guard let snapshot = snapshotItems(), currentTarget() == target,
              pasteboard.changeCount == snapshot.changeCount else { return false }

        let pasteCount = pasteboard.prepareForNewContents(with: .currentHostOnly)
        defer { restore(snapshot.items, ifUnchangedSince: pasteCount) }
        guard pasteboard.setString(text, forType: .string), pasteboard.changeCount == pasteCount else { return false }

        sendCommand(.paste(target.processID))
        await waitForCommand()
        return true
    }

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
        await withCheckedContinuation { continuation in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                continuation.resume()
            }
        }
    }

    private static func simulateCommand(_ command: Command) {
        let source = CGEventSource(stateID: .hidSystemState)

        let key: CGKeyCode = command == .copy ? 0x08 : 0x09
        for isDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: isDown)
            event?.flags = .maskCommand
            switch command {
            case .copy:
                event?.post(tap: .cghidEventTap)
            case .paste(let processID):
                event?.postToPid(processID)
            }
        }
    }
}
