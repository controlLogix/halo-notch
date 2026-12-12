import SwiftUI

/// Ribbon. Two offset folds and a continuous band on a 24-unit grid.
struct HaloMark: Shape {
    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        guard scale > 0 else { return Path() }
        var fold = Path()
        fold.move(to: CGPoint(x: 1, y: 14))
        fold.addLine(to: CGPoint(x: 1, y: 4.75))
        fold.addArc(center: CGPoint(x: 4.75, y: 4.75), radius: 3.75,
                    startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        fold.addLine(to: CGPoint(x: 8.5, y: 8.7))
        fold.addCurve(to: CGPoint(x: 1, y: 14), control1: CGPoint(x: 5, y: 9.3),
                      control2: CGPoint(x: 2.2, y: 10.7))
        fold.closeSubpath()
        var mark = fold
        mark.addPath(fold, transform: CGAffineTransform(a: -1, b: 0, c: 0, d: -1, tx: 24, ty: 24))
        mark.move(to: CGPoint(x: 1, y: 19.25))
        mark.addLine(to: CGPoint(x: 1, y: 16))
        mark.addCurve(to: CGPoint(x: 15.5, y: 4.75), control1: CGPoint(x: 1, y: 6),
                      control2: CGPoint(x: 15.5, y: 13))
        mark.addArc(center: CGPoint(x: 19.25, y: 4.75), radius: 3.75,
                    startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        mark.addLine(to: CGPoint(x: 23, y: 8))
        mark.addCurve(to: CGPoint(x: 8.5, y: 19.25), control1: CGPoint(x: 23, y: 18),
                      control2: CGPoint(x: 8.5, y: 11))
        mark.addArc(center: CGPoint(x: 4.75, y: 19.25), radius: 3.75,
                    startAngle: .zero, endAngle: .degrees(180), clockwise: false)
        mark.closeSubpath()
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
