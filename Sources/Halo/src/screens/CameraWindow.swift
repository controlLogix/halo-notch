import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

@MainActor
final class CameraWindow: NSObject, NSWindowDelegate {
    private static let owner = CameraWindow()
    private var window: NSWindow?
    static var current: NSWindow? { owner.window }
    private var capture: CameraCapture?

    static func show() {
        NSApp.activate(ignoringOtherApps: true)
        if let existing = owner.window {
            existing.makeKeyAndOrderFront(nil)
            return
        }
        let camera = CameraCapture()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 470),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        owner.window = window
        owner.capture = camera
        window.delegate = owner
        window.title = "Halo Camera"
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: CameraScreen(camera: camera))
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        capture?.stop()
        capture = nil
        window = nil
    }
}

private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspect
        view.layer = layer
        view.wantsLayer = true
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

private struct CameraScreen: View {
    @ObservedObject var camera: CameraCapture
    @State private var status = ""

    var body: some View {
        VStack(spacing: 15) {
            ZStack {
                Color.black
                if let photo = camera.photo, let image = NSImage(data: photo) {
                    Image(nsImage: image).resizable().scaledToFit()
                } else if let error = camera.error {
                    Text(error).padding().multilineTextAlignment(.center)
                } else {
                    CameraPreview(session: camera.session)
                    if !camera.ready { ProgressView() }
                }
            }.clipShape(RoundedRectangle(cornerRadius: 24))
            HStack {
                if let photo = camera.photo {
                    Button("Retake") { status = ""; Task { await camera.start() } }
                    Text(status).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Save photo…") {
                        let panel = NSSavePanel()
                        panel.allowedContentTypes = [.jpeg]
                        guard let window = CameraWindow.current else { return }
                        panel.nameFieldStringValue = "Halo Photo \(Int(Date().timeIntervalSince1970)).jpg"
                        panel.beginSheetModal(for: window) { response in
                            guard response == .OK, let url = panel.url else { return }
                            do { try photo.write(to: url, options: .atomic); status = "Saved \(url.lastPathComponent)" }
                            catch { status = "Couldn’t save. Choose another location." }
                        }
                    }.buttonStyle(.haloGlassProminent)
                } else if camera.error != nil {
                    if [.denied, .restricted].contains(AVCaptureDevice.authorizationStatus(for: .video)) {
                        Button("Camera settings") {
                            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
                        }
                    }
                    Button("Try again") { Task { await camera.start() } }
                } else {
                    Button { camera.shoot() } label: { Label("Take photo", systemImage: "camera.fill") }
                        .buttonStyle(.haloGlassProminent).keyboardShortcut(.space, modifiers: []).disabled(!camera.ready)
                }
            }.buttonStyle(.haloGlass)
        }
        .padding(18).frame(width: 620, height: 470).background(.ultraThinMaterial)
        .preferredColorScheme(.dark)
        .task { await camera.start() }
        .onDisappear { camera.stop() }
    }
}
