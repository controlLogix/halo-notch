import AppKit
import Carbon
import Security
import ApplicationServices

// MARK: - Paths

/// `--demo` runs with sample data in a temporary folder (used for the README screenshots).
enum Demo { static let on = CommandLine.arguments.contains("--demo") }

enum Paths {
    static let support: URL = {
        let u = Demo.on
            ? FileManager.default.temporaryDirectory.appendingPathComponent("HaloDemo", isDirectory: true)
            : FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Halo", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: u.path)
        return u
    }()

    static func dir(_ name: String) -> URL {
        let u = support.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    static var clipboardImages: URL { dir("ClipboardImages") }
    static var extensions: URL { dir("Extensions") }
    static var clipboardFile: URL { support.appendingPathComponent("clipboard.json") }
    static var shelfFile: URL { support.appendingPathComponent("shelf.json") }
    static var apiTokenFile: URL { support.appendingPathComponent("api-token") }

    /// The folder macOS saves screenshots and screen recordings to.
    static var screenshotFolder: URL {
        if Demo.on { return dir("DemoScreenshots") }
        if let custom = UserDefaults.standard.string(forKey: Pref.screenshotFolder), !custom.isEmpty {
            return URL(fileURLWithPath: (custom as NSString).expandingTildeInPath)
        }
        if let loc = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location"), !loc.isEmpty {
            return URL(fileURLWithPath: (loc as NSString).expandingTildeInPath)
        }
        return FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
    }
}

// MARK: - Preferences

enum Pref {
    static let historyLimit = "historyLimit"
    static let ignoredApps = "ignoredApps"
    static let pasteDirectly = "pasteDirectly"
    static let hoverDelay = "hoverDelay"
    static let apiEnabled = "apiEnabled"
    static let apiPort = "apiPort"
    static let screenshotFolder = "screenshotFolder"
    static let screenshotToasts = "screenshotToasts"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            historyLimit: 500,
            ignoredApps: "",
            pasteDirectly: true,
            hoverDelay: 0.12,
            apiEnabled: true,
            apiPort: 48620,
            screenshotToasts: true,
        ])
    }
}

// MARK: - Global hotkeys (Carbon, no permissions needed)

final class HotKey {
    private var ref: EventHotKeyRef?
    private static var handlers: [UInt32: () -> Void] = [:]
    private static var installed = false

    init(keyCode: UInt32, modifiers: UInt32, id: UInt32, handler: @escaping () -> Void) {
        HotKey.handlers[id] = handler
        HotKey.installIfNeeded()
        let hkID = EventHotKeyID(signature: OSType(0x48414C4F), id: id) // 'HALO'
        RegisterEventHotKey(keyCode, modifiers, hkID, GetApplicationEventTarget(), 0, &ref)
    }

    deinit { if let ref { UnregisterEventHotKey(ref) } }

    private static func installIfNeeded() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
            let id = hk.id
            DispatchQueue.main.async { HotKey.handlers[id]?() }
            return noErr
        }, 1, &spec, nil, nil)
    }
}

// MARK: - Keychain (extension secrets)

enum Keychain {
    static let service = "app.halo.secrets"

    static func get(_ account: String) -> String? {
        let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                kSecAttrService as String: service,
                                kSecAttrAccount as String: account,
                                kSecReturnData as String: true,
                                kSecMatchLimit as String: kSecMatchLimitOne]
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    @discardableResult
    static func set(_ value: String?, for account: String) -> Bool {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: service,
                                   kSecAttrAccount as String: account]
        guard let value, !value.isEmpty else {
            let status = SecItemDelete(base as CFDictionary)
            return status == errSecSuccess || status == errSecItemNotFound
        }
        let status = SecItemUpdate(base as CFDictionary, [kSecValueData as String: Data(value.utf8)] as CFDictionary)
        guard status == errSecItemNotFound else { return status == errSecSuccess }
        var add = base
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }
}

// MARK: - Pasting into the previous app

enum Paster {
    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestTrust() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
    }

    /// Re-activates `app` and sends Cmd+V to it.
    static func paste(into app: NSRunningApplication?) {
        app?.activate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            let src = CGEventSource(stateID: .combinedSessionState)
            let vKey: CGKeyCode = 9
            let down = CGEvent(keyboardEventSource: src, virtualKey: vKey, keyDown: true)
            let up = CGEvent(keyboardEventSource: src, virtualKey: vKey, keyDown: false)
            down?.flags = .maskCommand
            up?.flags = .maskCommand
            down?.post(tap: .cghidEventTap)
            up?.post(tap: .cghidEventTap)
        }
    }
}

// MARK: - Small helpers

extension Date {
    var relative: String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: self, relativeTo: Date())
    }
}

func revealInFinder(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
