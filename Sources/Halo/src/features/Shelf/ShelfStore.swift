import AppKit
import QuickLookThumbnailing
import UniformTypeIdentifiers

struct ShelfFile: Identifiable, Codable, Hashable {
    var id: String { path }
    var path: String
    var added = Date()
    var url: URL { URL(fileURLWithPath: path) }
    var name: String { url.lastPathComponent }
    var isVideo: Bool { ["mov", "mp4", "m4v"].contains(url.pathExtension.lowercased()) }
}

/// The shelf has two parts: files you drop on the notch, and the screenshots / screen
/// recordings macOS saves, picked up from the screenshot folder as they appear.
@MainActor
final class ShelfStore: ObservableObject {
    static let shared = ShelfStore()

    @Published private(set) var dropped: [ShelfFile] = []
    @Published private(set) var captures: [ShelfFile] = []

    private var source: DispatchSourceFileSystemObject?
    private var watchedFD: Int32 = -1
    private var known: Set<String> = []
    private var firstScan = true

    private init() {
        load()
        watchCaptures()
    }

    // MARK: Dropped files

    func add(urls: [URL]) {
        for u in urls where !dropped.contains(where: { $0.path == u.path }) {
            dropped.insert(ShelfFile(path: u.path), at: 0)
        }
        save()
    }

    func remove(_ f: ShelfFile) {
        dropped.removeAll { $0.path == f.path }
        save()
    }

    func clearDropped() { dropped.removeAll(); save() }

    // MARK: Screenshots and recordings

    func watchCaptures() {
        source?.cancel()
        if watchedFD >= 0 { close(watchedFD) }
        let folder = Paths.screenshotFolder
        watchedFD = open(folder.path, O_EVTONLY)
        rescan()
        guard watchedFD >= 0 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: watchedFD, eventMask: [.write, .rename, .delete], queue: .main)
        src.setEventHandler { [weak self] in
            // macOS writes a hidden temp file first, then renames it; give it a moment.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self?.rescan() }
        }
        src.resume()
        source = src
    }

    func rescan() {
        let folder = Paths.screenshotFolder
        let fm = FileManager.default
        let exts: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff", "mov", "mp4"]
        guard let urls = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.creationDateKey],
                                                     options: [.skipsHiddenFiles]) else { captures = []; return }
        let prefixes = ["Screenshot", "Screen Recording", "Screen Shot", "CleanShot"]
        let found = urls
            .filter { exts.contains($0.pathExtension.lowercased()) }
            .filter { u in folder.path.hasSuffix("Screenshots") || prefixes.contains(where: { u.lastPathComponent.hasPrefix($0) }) }
            .map { u -> ShelfFile in
                let d = (try? u.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                return ShelfFile(path: u.path, added: d)
            }
            .sorted { $0.added > $1.added }
        let newOnes = found.filter { !known.contains($0.path) }
        captures = Array(found.prefix(60))
        known = Set(found.map(\.path))
        if !firstScan, let newest = newOnes.first, UserDefaults.standard.bool(forKey: Pref.screenshotToasts) {
            NotchState.shared.showToast(icon: newest.isVideo ? "record.circle" : "camera.viewfinder",
                                        title: newest.isVideo ? "Recording saved" : "Screenshot saved",
                                        body: "Open the shelf to drag it anywhere", tab: .shelf)
        }
        firstScan = false
    }

    // MARK: Capture commands

    func captureArea() { runScreencapture(["-i"]) }
    func captureWindow() { runScreencapture(["-iW"]) }
    func captureScreen() { runScreencapture([]) }

    /// Opens the system screenshot toolbar, which also records video.
    func openRecorder() {
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Utilities/Screenshot.app"),
                                           configuration: .init())
    }

    private func runScreencapture(_ args: [String]) {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let out = Paths.screenshotFolder.appendingPathComponent("Screenshot \(f.string(from: Date())).png")
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        p.arguments = args + [out.path]
        NotchController.shared.collapse()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { try? p.run() }
    }

    // MARK: File actions

    func trash(_ f: ShelfFile) {
        NSWorkspace.shared.recycle([f.url]) { _, _ in DispatchQueue.main.async { self.rescan() } }
        remove(f)
    }

    func copyToClipboard(_ f: ShelfFile) {
        let pb = NSPasteboard.general
        pb.clearContents()
        if !f.isVideo, let img = NSImage(contentsOf: f.url) { pb.writeObjects([f.url as NSURL, img]) }
        else { pb.writeObjects([f.url as NSURL]) }
    }

    // MARK: Persistence

    private func load() {
        guard let d = try? Data(contentsOf: Paths.shelfFile),
              let files = try? JSONDecoder().decode([ShelfFile].self, from: d) else { return }
        dropped = files.filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func save() {
        if let d = try? JSONEncoder().encode(dropped) { try? d.write(to: Paths.shelfFile, options: .atomic) }
    }
}

// MARK: - Thumbnails

@MainActor
final class Thumbnails {
    static let shared = Thumbnails()
    private let cache = NSCache<NSString, NSImage>()

    func image(for url: URL, size: CGSize, done: @escaping (NSImage?) -> Void) {
        let key = "\(url.path)|\(Int(size.width))"
        if let hit = cache.object(forKey: key as NSString) { done(hit); return }
        let req = QLThumbnailGenerator.Request(fileAt: url, size: size, scale: NSScreen.main?.backingScaleFactor ?? 2,
                                               representationTypes: .thumbnail)
        QLThumbnailGenerator.shared.generateBestRepresentation(for: req) { rep, _ in
            DispatchQueue.main.async {
                let img = rep?.nsImage ?? NSWorkspace.shared.icon(forFile: url.path)
                self.cache.setObject(img, forKey: key as NSString)
                done(img)
            }
        }
    }
}
