import Vision
import AppKit

enum TextRecognition {
    static func recognize(_ url: URL) async throws -> String {
        try recognize(VNImageRequestHandler(url: url))
    }

    static func recognize(_ data: Data) async throws -> String {
        try recognize(VNImageRequestHandler(data: data))
    }

    private static func recognize(_ handler: VNImageRequestHandler) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        try handler.perform([request])
        return (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }

    @MainActor static func copy(from url: URL) {
        Task {
            let text = try? await recognize(url)
            let state = NotchState.shared
            guard let text, !text.isEmpty else {
                state.showToast(icon: "text.viewfinder", title: "No readable text found")
                return
            }
            ClipboardStore.shared.addAndCopy(text: text)
            state.showToast(icon: "checkmark.circle", title: "Text copied", tab: .clipboard)
        }
    }
}
