import AppKit

/// `Halo --demo`: sample clipboard, screenshots and a neutral backdrop, all in a temp folder.
/// Used to take README screenshots without showing anything from the real Mac.
@MainActor
enum DemoMode {
    private static var backdrop: NSWindow?

    static func prepare() {
        let fm = FileManager.default
        for f in (try? fm.contentsOfDirectory(at: Paths.support, includingPropertiesForKeys: nil)) ?? [] {
            try? fm.removeItem(at: f)
        }
        writeSampleScreenshots()
        writeSampleClipboard()
        if CommandLine.arguments.contains("--demo-context") {
            let image = gradientImage(size: NSSize(width: 800, height: 500), colors: [.systemIndigo, .systemTeal], label: "Dashboard", bars: true)
            if let tiff = image.tiffRepresentation, let data = NSBitmapImageRep(data: tiff)?.representation(using: .jpeg, properties: [:]) {
                AskSession.shared.context = .image("Safari · Window", data)
                AskSession.shared.prompt = "What stands out in this chart?"
            }
        }
    }

    // MARK: Sample data

    private static func gradientImage(size: NSSize, colors: [NSColor], label: String?, bars: Bool) -> NSImage {
        let img = NSImage(size: size)
        img.lockFocus()
        NSGradient(colors: colors)?.draw(in: NSRect(origin: .zero, size: size), angle: 35)
        if bars {
            NSColor.white.withAlphaComponent(0.18).setFill()
            for i in 0..<6 {
                let h = CGFloat(40 + (i * 37) % 160)
                NSBezierPath(roundedRect: NSRect(x: 60 + CGFloat(i) * 90, y: 60, width: 56, height: h), xRadius: 8, yRadius: 8).fill()
            }
            NSColor.white.withAlphaComponent(0.25).setFill()
            NSBezierPath(roundedRect: NSRect(x: 40, y: size.height - 90, width: size.width - 80, height: 40), xRadius: 10, yRadius: 10).fill()
        }
        if let label {
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 44, weight: .bold),
                                                        .foregroundColor: NSColor.white.withAlphaComponent(0.85)]
            (label as NSString).draw(at: NSPoint(x: 50, y: size.height / 2 - 10), withAttributes: attrs)
        }
        img.unlockFocus()
        return img
    }

    private static func png(_ img: NSImage) -> Data? {
        guard let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }

    private static func writeSampleScreenshots() {
        let palettes: [[NSColor]] = [
            [.systemIndigo, .systemTeal], [.systemPink, .systemOrange], [.systemBlue, .systemPurple],
            [.systemGreen, .systemTeal], [.systemOrange, .systemRed], [.systemGray, .systemBlue],
        ]
        let labels = ["Dashboard", "Design review", "Q4 plan", "Release notes", "Mockup", "Sketch"]
        for (i, p) in palettes.enumerated() {
            let img = gradientImage(size: NSSize(width: 800, height: 500), colors: p, label: labels[i], bars: i % 2 == 0)
            let url = Paths.screenshotFolder.appendingPathComponent(String(format: "Screenshot 2026-12-12 at 10.%02d.00.png", 50 - i * 7))
            try? png(img)?.write(to: url)
            // newest first by creation date
            try? FileManager.default.setAttributes([.creationDate: Date().addingTimeInterval(Double(-i * 600))], ofItemAtPath: url.path)
        }
    }

    private static func writeSampleClipboard() {
        let now = Date()
        let imgName = "demo.png"
        if let d = png(gradientImage(size: NSSize(width: 600, height: 400), colors: [.systemTeal, .systemIndigo], label: "Hero image", bars: false)) {
            try? d.write(to: Paths.clipboardImages.appendingPathComponent(imgName))
        }
        var items: [ClipItem] = [
            ClipItem(kind: .text, text: "func greet(_ name: String) -> String {\n    \"Hello, \\(name)!\"\n}", digest: "1",
                     date: now.addingTimeInterval(-40), sourceApp: "Xcode"),
            ClipItem(kind: .link, text: "https://developer.apple.com/documentation/swiftui/glass", digest: "2",
                     date: now.addingTimeInterval(-300), sourceApp: "Safari"),
            ClipItem(kind: .image, imageFile: imgName, digest: "3", date: now.addingTimeInterval(-900), sourceApp: "Preview"),
            ClipItem(kind: .color, text: "#5E5CE6", digest: "4", date: now.addingTimeInterval(-1500), sourceApp: "Figma"),
            ClipItem(kind: .text, text: "Meeting moved to Thursday 3 pm. Agenda: roadmap, hiring, launch checklist.", digest: "5",
                     date: now.addingTimeInterval(-3600), sourceApp: "Notes"),
            ClipItem(kind: .file, files: ["/Applications/Safari.app"], digest: "6", date: now.addingTimeInterval(-7200), sourceApp: "Finder"),
            ClipItem(kind: .text, text: "brew install --cask halo", digest: "7", date: now.addingTimeInterval(-86400), sourceApp: "Terminal"),
        ]
        items[1].pinned = true
        items[1].useCount = 4
        if let d = try? JSONEncoder().encode(items) { try? d.write(to: Paths.clipboardFile) }
    }

    // MARK: Backdrop

    static func showBackdrop() {
        guard let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main else { return }
        let w = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        w.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 2)
        w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        w.ignoresMouseEvents = true
        let view = NSImageView(frame: NSRect(origin: .zero, size: screen.frame.size))
        view.imageScaling = .scaleAxesIndependently
        let img = NSImage(size: screen.frame.size)
        img.lockFocus()
        let r = NSRect(origin: .zero, size: screen.frame.size)
        NSGradient(colors: [NSColor(red: 0.06, green: 0.09, blue: 0.20, alpha: 1),
                            NSColor(red: 0.16, green: 0.10, blue: 0.32, alpha: 1),
                            NSColor(red: 0.02, green: 0.30, blue: 0.36, alpha: 1)])?.draw(in: r, angle: -30)
        for (c, rect) in [(NSColor.systemTeal, NSRect(x: r.midX - 520, y: r.maxY - 420, width: 380, height: 380)),
                          (NSColor.systemPink, NSRect(x: r.midX + 160, y: r.maxY - 360, width: 300, height: 300)),
                          (NSColor.systemIndigo, NSRect(x: r.midX - 120, y: r.maxY - 700, width: 420, height: 420))] {
            c.withAlphaComponent(0.35).setFill()
            NSBezierPath(ovalIn: rect).fill()
        }
        img.unlockFocus()
        view.image = img
        w.contentView = view
        w.orderFrontRegardless()
        backdrop = w
        NotchController.shared.panel.orderFrontRegardless()
    }
}
