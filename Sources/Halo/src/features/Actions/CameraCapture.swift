import AVFoundation
import Combine

/// Session changes and shutter requests share one serial queue. Only video is requested.
/// Published state is main-actor isolated. Capture session mutations are confined to queue.
final class CameraCapture: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "app.halo.camera")
    private let output = AVCapturePhotoOutput()
    @MainActor @Published private(set) var ready = false
    @MainActor @Published private(set) var photo: Data?
    @MainActor @Published private(set) var error: String?
    @MainActor private var visible = false

    @MainActor func start() async {
        visible = true
        error = nil
        photo = nil
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            error = "Allow Halo in System Settings → Privacy & Security → Camera."
            return
        }
        guard visible, !Task.isCancelled else { return }
        queue.async {
            if self.session.inputs.isEmpty {
                guard let camera = AVCaptureDevice.default(for: .video),
                      let input = try? AVCaptureDeviceInput(device: camera), self.session.canAddInput(input) else {
                    self.fail("No available camera. Connect a camera and try again.")
                    return
                }
                self.session.addInput(input)
                guard self.session.canAddOutput(self.output) else {
                    self.session.removeInput(input)
                    self.fail("This camera doesn’t support still photos.")
                    return
                }
                self.session.addOutput(self.output)
            }
            self.session.startRunning()
            let running = self.session.isRunning
            DispatchQueue.main.async {
                guard self.visible else { return }
                self.ready = running
                if !running { self.error = "Camera unavailable. Close other camera apps and try again." }
            }
        }
    }

    @MainActor func stop() {
        visible = false
        ready = false
        queue.async { self.session.stopRunning() }
    }

    @MainActor func shoot() {
        guard ready else { return }
        ready = false
        queue.async {
            guard self.session.isRunning, self.output.connection(with: .video)?.isActive == true else {
                self.fail("Camera disconnected. Reconnect it and try again.")
                return
            }
            guard self.output.availablePhotoCodecTypes.contains(.jpeg) else {
                self.fail("This camera doesn’t support JPEG capture.")
                return
            }
            self.output.capturePhoto(with: AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg]), delegate: self)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation() else {
            fail("Couldn’t capture the photo. Try again.")
            return
        }
        DispatchQueue.main.async {
            guard self.visible else { return }
            self.photo = data
            self.stop()
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        if error != nil { fail("Capture failed. Try again.") }
    }

    private func fail(_ message: String) {
        DispatchQueue.main.async {
            guard self.visible else { return }
            self.error = message
            self.stop()
        }
    }
}
