import AppKit

struct ReplacementTarget: Equatable {
    let processID: pid_t
    let field: AXUIElement
    let range: NSRange
    let text: String

    @MainActor
    static func current() -> Self? {
        guard let processID = NSWorkspace.shared.frontmostApplication?.processIdentifier,
              processID != ProcessInfo.processInfo.processIdentifier else { return nil }

        let app = AXUIElementCreateApplication(processID)
        guard let field: AXUIElement = attribute(kAXFocusedUIElementAttribute, of: app, type: AXUIElementGetTypeID()),
              let value: AXValue = attribute(kAXSelectedTextRangeAttribute, of: field, type: AXValueGetTypeID()),
              let text: String = attribute(kAXSelectedTextAttribute, of: field, type: CFStringGetTypeID()),
              !text.isEmpty else { return nil }

        var range = CFRange()
        guard AXValueGetValue(value, .cfRange, &range),
              range.location >= 0, range.length > 0 else { return nil }
        let selection = NSRange(location: range.location, length: range.length)
        return Self(processID: processID, field: field, range: selection, text: text)
    }

    private static func attribute<T>(_ name: String, of element: AXUIElement, type: CFTypeID) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success,
              let value, CFGetTypeID(value) == type else { return nil }
        return value as? T
    }
}
