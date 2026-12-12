import SwiftUI

/// Eclipse. The capsule and the open arc share a 24-unit square.
struct HaloMark: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        guard scale > 0 else { return Path() }
        var arc = Path()
        arc.addArc(center: CGPoint(x: 12, y: 12), radius: 9.6,
                   startAngle: .degrees(-56), endAngle: .degrees(236), clockwise: false)
        var mark = arc.strokedPath(StrokeStyle(lineWidth: 2.8, lineCap: .round))
        mark.addRoundedRect(in: CGRect(x: 9.3, y: 1, width: 5.4, height: 2.6),
                            cornerSize: CGSize(width: 1.3, height: 1.3))
        return mark.applying(CGAffineTransform(a: scale, b: 0, c: 0, d: scale,
                                             tx: rect.midX - 12 * scale, ty: rect.midY - 12 * scale))
    }

    // Use the original artwork in-app, without the system's outer icon plate.
    @MainActor static let artwork: NSImage = {
        if let url = Bundle.main.url(forResource: "Halo", withExtension: "icns"),
           let image = NSImage(contentsOf: url) { return image }
        return NSApp.applicationIconImage
    }()

    static func menuImage() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setFillColor(NSColor.black.cgColor)
            context.addPath(HaloMark().path(in: rect).cgPath)
            context.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Halo"
        return image
    }
}
