import AppKit
import SwiftUI

@MainActor
final class NotchState: ObservableObject {
    static let shared = NotchState()

    enum Tab: String, CaseIterable, Identifiable {
        case today, clipboard, shelf, ask, extensions, actions
        var id: String { rawValue }
        var title: String {
            switch self { case .today: "Today"; case .clipboard: "Clipboard"; case .shelf: "Shelf"; case .ask: "Ask"; case .extensions: "Extensions"; case .actions: "Actions" }
        }
        var icon: String {
            switch self { case .today: "sun.max.fill"; case .clipboard: "doc.on.clipboard"; case .shelf: "tray.full"; case .ask: "sparkles"; case .extensions: "puzzlepiece.extension"; case .actions: "square.grid.2x2.fill" }
        }
    }

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var icon: String
        var title: String
        var body: String?
        var tab: Tab?
    }

    @Published var actions = QuickAction.load() {
        didSet {
            if !Demo.on, let data = try? JSONEncoder().encode(actions) {
                UserDefaults.standard.set(data, forKey: QuickAction.storageKey)
            }
        }
    }
    @Published var latestDownload: URL?
    @Published var activity: [AgentActivity] = []
    @Published var keepOpen = false
    @Published var focus = FocusCountdown()
    @Published var expanded = false
    @Published var tab: Tab = .today
    @Published var toast: Toast?
    @Published var notchSize = CGSize(width: 200, height: 32)
    @Published var hasNotch = true
    @Published var hovering = false

    // Clipboard UI state lives here so the keyboard monitor can drive it.
    @Published var clipQuery = ""
    @Published var clipFilter: ClipFilter = .all
    @Published var clipSelection = 0
    @Published var searchFocusToken = 0

    var previousApp: NSRunningApplication?

    var visibleClips: [ClipItem] { ClipboardStore.shared.filtered(query: clipQuery, filter: clipFilter) }

    func showToast(icon: String, title: String, body: String? = nil, tab: Tab? = nil, seconds: Double = 4) {
        let t = Toast(icon: icon, title: title, body: body, tab: tab)
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { toast = t }
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            guard self?.toast?.id == t.id else { return }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) { self?.toast = nil }
        }
    }
}

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Owns the transparent panel over the notch and decides when it opens and closes.
@MainActor
final class NotchController {
    static let shared = NotchController()
    static let expandedSize = CGSize(width: 780, height: 428)

    let state = NotchState.shared
    private(set) var panel: NotchPanel!
    private var timer: Timer?
    private var hoverStart: Date?
    private var leaveStart: Date?
    private var openedByKeyboard = false
    private var lastDragCount = NSPasteboard(name: .drag).changeCount
    private var monitors: [Any] = []

    func setup() {
        panel = NotchPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                           backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.ignoresMouseEvents = true

        let host = NSHostingView(rootView: NotchRootView().environmentObject(state))
        host.sizingOptions = []
        panel.contentView = host
        layout()
        panel.orderFrontRegardless()

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.layout() }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        installEventMonitors()
    }

    static func screenKey(_ screen: NSScreen) -> String {
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        return number?.stringValue ?? screen.localizedName
    }

    private func targetScreen() -> NSScreen {
        if !Demo.on, let selected = UserDefaults.standard.string(forKey: "panel.display"),
           let screen = NSScreen.screens.first(where: { Self.screenKey($0) == selected }) { return screen }
        return NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main ?? NSScreen.screens[0]
    }

    func layout() {
        let s = targetScreen()
        let f = s.frame
        if s.safeAreaInsets.top > 0, let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            state.notchSize = CGSize(width: f.width - l.width - r.width, height: s.safeAreaInsets.top)
            state.hasNotch = true
        } else {
            state.notchSize = CGSize(width: 180, height: max(24, NSStatusBar.system.thickness))
            state.hasNotch = false
        }
        let size = Self.expandedSize
        panel.setFrame(NSRect(x: f.midX - size.width / 2, y: f.maxY - size.height,
                              width: size.width, height: size.height), display: true)
    }

    // MARK: Hover / drag tracking

    private var notchHotRect: NSRect {
        let pf = panel.frame
        let ns = state.notchSize
        var w = ns.width + (state.focus.active ? 144 : AskSession.shared.task != nil ? 82 : Agenda.shared.minutes != nil ? 112 : 24)
        var h = ns.height + 6
        if state.toast != nil { w = ns.width + 280; h = ns.height + 44 }
        return NSRect(x: pf.midX - w / 2, y: pf.maxY - h, width: w, height: h)
    }

    private var expandedRect: NSRect {
        let pf = panel.frame
        return NSRect(x: pf.minX, y: pf.minY, width: pf.width, height: pf.height).insetBy(dx: -8, dy: -8)
    }

    private func tick() {
        if AskSession.shared.capturing { return }
        if state.focus.expired(at: Date()) {
            let message = state.focus.advance()
            state.showToast(icon: "checkmark.circle.fill", title: message, tab: .today)
        }
        if Demo.on { panel.ignoresMouseEvents = false; return }
        let m = NSEvent.mouseLocation
        let buttonDown = NSEvent.pressedMouseButtons & 1 == 1
        let dragCount = NSPasteboard(name: .drag).changeCount
        let dragging = buttonDown && dragCount != lastDragCount
        if !buttonDown { lastDragCount = dragCount }

        if !state.expanded {
            let inside = notchHotRect.contains(m)
            panel.ignoresMouseEvents = !inside
            if state.hovering != inside {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { state.hovering = inside }
            }
            if inside {
                if hoverStart == nil { hoverStart = Date() }
                let delay = UserDefaults.standard.double(forKey: Pref.hoverDelay)
                if dragging { expand(tab: .shelf) }
                else if !buttonDown, Date().timeIntervalSince(hoverStart!) >= delay { expand() }
            } else {
                hoverStart = nil
            }
        } else {
            panel.ignoresMouseEvents = false
            if expandedRect.contains(m) {
                leaveStart = nil
                openedByKeyboard = false
            } else if (state.tab == .ask && AskSession.shared.task != nil) || panel.firstResponder is NSTextView {
                leaveStart = nil
            } else if !state.keepOpen && !openedByKeyboard && !buttonDown {
                if leaveStart == nil { leaveStart = Date() }
                if Date().timeIntervalSince(leaveStart!) > 0.35 { collapse() }
            }
        }
    }

    private func installEventMonitors() {
        // Esc closes; arrows / return / Cmd+1…9 drive the clipboard list.
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] e in
            guard let self, self.state.expanded else { return e }
            return self.handleKey(e) ? nil : e
        }) { monitors.append(m) }
        // Clicking anywhere else closes a keyboard-opened panel.
        if Demo.on { return }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.state.expanded, !self.state.keepOpen, !self.expandedRect.contains(NSEvent.mouseLocation) else { return }
                self.collapse()
            }
        }) { monitors.append(m) }
    }

    private func handleKey(_ e: NSEvent) -> Bool {
        switch e.keyCode {
        case 53: collapse(); return true // esc
        default: break
        }
        guard state.tab == .clipboard else { return false }
        let clips = state.visibleClips
        switch e.keyCode {
        case 125: state.clipSelection = min(state.clipSelection + 1, max(clips.count - 1, 0)); return true
        case 126: state.clipSelection = max(state.clipSelection - 1, 0); return true
        case 36, 76:
            if clips.indices.contains(state.clipSelection) {
                use(clips[state.clipSelection], plain: e.modifierFlags.contains(.shift))
            }
            return true
        default: break
        }
        if e.modifierFlags.contains(.command), let ch = e.charactersIgnoringModifiers, let n = Int(ch), (1...9).contains(n) {
            if clips.indices.contains(n - 1) { use(clips[n - 1]) }
            return true
        }
        return false
    }

    // MARK: Open / close

    func expand(tab: NotchState.Tab? = nil, viaKeyboard: Bool = false) {
        if let front = NSWorkspace.shared.frontmostApplication, front.bundleIdentifier != Bundle.main.bundleIdentifier {
            state.previousApp = front
        }
        if let tab { state.tab = tab }
        openedByKeyboard = viaKeyboard
        leaveStart = nil
        panel.ignoresMouseEvents = false
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.88)) {
            state.expanded = true
            state.hovering = false
        }
        if viaKeyboard {
            panel.makeKeyAndOrderFront(nil)
            state.searchFocusToken += 1
        }
    }

    func collapse(restoreFocus: Bool = true) {
        guard state.expanded else { return }
        state.keepOpen = false
        let wasKey = panel.isKeyWindow
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? nil : .spring(response: 0.29, dampingFraction: 0.9)) { state.expanded = false }
        hoverStart = Date.distantFuture // don't immediately re-open while the pointer is still on the notch
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.hoverStart = nil }
        state.clipSelection = 0
        if wasKey && restoreFocus { state.previousApp?.activate() }
    }

    func toggle(tab: NotchState.Tab? = nil) {
        if state.expanded && (tab == nil || state.tab == tab) { collapse() } else { expand(tab: tab, viaKeyboard: true) }
    }

    /// Click on a clipboard item: copy it, close, and paste into the app you came from.
    func use(_ item: ClipItem, plain: Bool = false) {
        ClipboardStore.shared.copy(item, plainText: plain)
        let target = state.previousApp
        collapse()
        if UserDefaults.standard.bool(forKey: Pref.pasteDirectly) && Paster.isTrusted {
            Paster.paste(into: target)
        } else {
            state.showToast(icon: "checkmark.circle", title: "Copied", body: Paster.isTrusted ? nil : "Allow Accessibility in Settings to paste directly", seconds: 2)
        }
    }
}
