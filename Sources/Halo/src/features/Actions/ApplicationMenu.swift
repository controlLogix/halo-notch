import AppKit
import ApplicationServices

/// Resolve a single menu level at a time. Never persist AX handles or use menu indexes.
enum ApplicationMenu {
    struct Entry: Hashable {
        let title: String
        let submenu: Bool
    }

    enum Failure: LocalizedError {
        case access, missing, disabled
        var errorDescription: String? {
            switch self {
            case .access: "Allow Halo in Accessibility to read and use app menus."
            case .missing: "Open the app and check that the menu command still exists."
            case .disabled: "That command is unavailable in the current window."
            }
        }
    }

    private static func value(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
        var item: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, key as CFString, &item) == .success else { return nil }
        return item
    }

    private static func children(_ element: AXUIElement) -> [AXUIElement] {
        value(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
    }

    private static func menu(_ element: AXUIElement) -> AXUIElement? {
        children(element).first { value($0, kAXRoleAttribute) as? String == kAXMenuRole }
    }

    private static func resolve(pid: pid_t, path: [String]) throws -> AXUIElement {
        guard AXIsProcessTrusted() else { throw Failure.access }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 1)
        guard let bar = value(app, kAXMenuBarAttribute), CFGetTypeID(bar) == AXUIElementGetTypeID() else { throw Failure.missing }
        var element = bar as! AXUIElement
        for (index, title) in path.enumerated() {
            let parent = index == 0 ? element : menu(element)
            guard let parent else { throw Failure.missing }
            let matches = children(parent).filter { value($0, kAXTitleAttribute) as? String == title }
            guard matches.count == 1, let match = matches.first else { throw Failure.missing }
            element = match
        }
        return element
    }

    static func entries(pid: pid_t, path: [String]) async throws -> [Entry] {
        let element = try resolve(pid: pid, path: path)
        guard let parent = path.isEmpty ? element : menu(element) else { throw Failure.missing }
        var entries: [Entry] = []
        for child in children(parent) {
            try Task.checkCancellation()
            guard let title = value(child, kAXTitleAttribute) as? String, !title.isEmpty, title != "Apple" else { continue }
            entries.append(Entry(title: title, submenu: menu(child) != nil))
        }
        return entries.filter { entry in entries.lazy.filter { $0.title == entry.title }.prefix(2).count == 1 }
    }

    static func press(pid: pid_t, path: [String]) async throws {
        guard path.count >= 2 else { throw Failure.missing }
        let command = try resolve(pid: pid, path: path)
        guard menu(command) == nil, value(command, kAXEnabledAttribute) as? Bool == true,
              AXUIElementPerformAction(command, kAXPressAction as CFString) == .success else { throw Failure.disabled }
    }
}
