import AppKit
import PDFKit
import UniformTypeIdentifiers

enum ShelfConversion: String, CaseIterable {
    case png, jpg, pdf, txt

    static func targets(for source: URL) -> [Self] {
        let ext = source.pathExtension.lowercased()
        if ext == "pdf" { return [.txt] }
        guard let type = UTType(filenameExtension: ext), type.conforms(to: .image) else { return [] }
        return [.png, .jpg, .pdf].filter { $0.rawValue != ext }
    }

    func convert(_ url: URL) throws -> Data {
        if self == .txt {
            guard let text = PDFDocument(url: url)?.string, !text.isEmpty else { throw AskError("No selectable text in this PDF.") }
            return Data(text.utf8)
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw AskError("Unable to read image.") }
        if self == .pdf {
            let doc = PDFDocument()
            guard let page = PDFPage(image: NSImage(cgImage: image, size: .zero)) else { throw AskError("Cannot create PDF.") }
            doc.insert(page, at: 0)
            guard let data = doc.dataRepresentation() else { throw AskError("Cannot save PDF.") }
            return data
        }
        guard let data = NSBitmapImageRep(cgImage: image).representation(using: self == .png ? .png : .jpeg,
                                                                         properties: [.compressionFactor: 0.9]) else {
            throw AskError("Conversion failed.")
        }
        return data
    }

    @MainActor func export(_ url: URL) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: rawValue)!]
        panel.nameFieldStringValue = url.deletingPathExtension().lastPathComponent + "." + rawValue
        NotchController.shared.collapse(restoreFocus: false)
        NSApp.activate(ignoringOtherApps: true)
        panel.begin { result in
            guard result == .OK, let target = panel.url, target.standardizedFileURL != url.standardizedFileURL else { return }
            Task { @MainActor in
                do {
                    try await Task.detached { try self.convert(url).write(to: target, options: .atomic) }.value
                    ShelfStore.shared.add(urls: [target])
                    NotchState.shared.showToast(icon: "checkmark.circle", title: "Added converted copy", tab: .shelf)
                } catch {
                    NotchState.shared.showToast(icon: "exclamationmark.triangle", title: "Conversion failed", body: error.localizedDescription)
                }
            }
        }
    }
}
