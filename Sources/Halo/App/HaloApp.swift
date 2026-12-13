import AppKit
import Carbon
import SwiftUI

@main
@MainActor
enum HaloMain {
    static let delegate = AppDelegate()

    static func main() {
        let app = NSApplication.shared
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var guide: NSWindow?
    private var statusItem: NSStatusItem!
    private var hotkeys: [HotKey] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--design") {
            let window = NSWindow(contentViewController: NSHostingController(rootView: DesignGuideView()))
            window.title = "Halo Design"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            guide = window
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        Pref.registerDefaults()
        if Demo.on { DemoMode.prepare() }
        _ = ClipboardStore.shared
        _ = ShelfStore.shared
        _ = ExtensionManager.shared
        NotchController.shared.setup()
        LocalAPIServer.shared.start()
        if CommandLine.arguments.contains("--open") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                let tab = CommandLine.arguments.firstIndex(of: "--tab").flatMap {
                    CommandLine.arguments.indices.contains($0 + 1) ? NotchState.Tab(rawValue: CommandLine.arguments[$0 + 1]) : nil
                }
                NotchController.shared.expand(tab: tab, viaKeyboard: true)
            }
        }
        if Demo.on {
            DemoMode.showBackdrop()
            ClipboardStore.shared.paused = true
            if CommandLine.arguments.contains("--action-settings") { SettingsWindow.show(tab: .actions) }
            return
        }
        LiveStatus.shared.configure()
        setupStatusItem()

        let mods = UInt32(controlKey | cmdKey)
        hotkeys = [
            HotKey(keyCode: UInt32(kVK_ANSI_T), modifiers: mods, id: 8) { NotchController.shared.toggle(tab: .today) },
            HotKey(keyCode: UInt32(kVK_ANSI_V), modifiers: mods, id: 1) { NotchController.shared.toggle(tab: .clipboard) },
            HotKey(keyCode: UInt32(kVK_ANSI_S), modifiers: mods, id: 2) { NotchController.shared.toggle(tab: .shelf) },
            HotKey(keyCode: UInt32(kVK_ANSI_U), modifiers: mods | UInt32(shiftKey), id: 7) {
                AskSession.shared.attach(.area, shortcut: true)
            },
            HotKey(keyCode: UInt32(kVK_ANSI_U), modifiers: mods, id: 6) { AskSession.shared.attach(.automatic, shortcut: true) },
            HotKey(keyCode: UInt32(kVK_ANSI_J), modifiers: mods, id: 4) { NotchController.shared.toggle(tab: .ask) },
            HotKey(keyCode: UInt32(kVK_ANSI_K), modifiers: mods, id: 5) { NotchController.shared.toggle(tab: .actions) },
            HotKey(keyCode: UInt32(kVK_ANSI_E), modifiers: mods, id: 3) { NotchController.shared.toggle(tab: .extensions) },
        ]

    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        guide != nil
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = HaloMark.menuImage()
        let menu = NSMenu()
        menu.addItem(item("Today", "t") { NotchController.shared.expand(tab: .today, viaKeyboard: true) })
        menu.addItem(item("Clipboard", "v") { NotchController.shared.expand(tab: .clipboard, viaKeyboard: true) })
        menu.addItem(item("Shelf", "s") { NotchController.shared.expand(tab: .shelf, viaKeyboard: true) })
        menu.addItem(item("Actions", "k") { NotchController.shared.expand(tab: .actions, viaKeyboard: true) })
        menu.addItem(item("Ask about screen", "u") { AskSession.shared.attach(.automatic, shortcut: true) })
        menu.addItem(item("Ask", "j") { NotchController.shared.expand(tab: .ask, viaKeyboard: true) })
        menu.addItem(item("Extensions", "e") { NotchController.shared.expand(tab: .extensions, viaKeyboard: true) })
        menu.addItem(.separator())
        menu.addItem(item("Settings…", ",") { SettingsWindow.show() })
        menu.addItem(.separator())
        menu.addItem(item("Quit Halo", "q") { NSApp.terminate(nil) })
        statusItem.menu = menu
    }

    private var actions: [ClosureMenuItem] = []
    private func item(_ title: String, _ key: String, _ action: @escaping () -> Void) -> NSMenuItem {
        let i = ClosureMenuItem(title: title, action: action, key: key)
        actions.append(i)
        return i
    }
}

final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void
    init(title: String, action: @escaping () -> Void, key: String) {
        handler = action
        super.init(title: title, action: #selector(fire), keyEquivalent: key)
        target = self
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func fire() { handler() }
}
