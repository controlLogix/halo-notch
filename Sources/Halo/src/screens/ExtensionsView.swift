import SwiftUI

struct ExtensionsView: View {
    @ObservedObject var mgr = ExtensionManager.shared
    @State private var selectedID: String?

    var body: some View {
        let exts = mgr.enabledExtensions
        let current = exts.first(where: { $0.id == selectedID }) ?? exts.first

        HStack(spacing: 10) {
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(exts) { e in
                        Button { selectedID = e.id } label: {
                            HStack(spacing: 8) {
                                Image(systemName: e.icon ?? "puzzlepiece").frame(width: 18)
                                Text(e.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                                Spacer(minLength: 0)
                                if !mgr.hasAllSecrets(e) {
                                    Image(systemName: "key").font(.system(size: 9)).foregroundStyle(.orange)
                                }
                            }
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .haloCard(selected: e.id == current?.id)
                    }
                    Button {
                        NotchController.shared.collapse()
                        SettingsWindow.show(tab: .extensions)
                    } label: {
                        Label("Manage", systemImage: "plus").font(.system(size: 11)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.haloGlass)
                }
                .padding(2)
            }
            .frame(width: 186)

            if let current {
                ExtensionDetail(ext: current).id(current.id)
            } else {
                Text("No extensions turned on. Open Settings › Extensions.")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

struct ExtensionDetail: View {
    let ext: ExtManifest
    @ObservedObject var mgr = ExtensionManager.shared
    @State private var input = ""
    @State private var output: ActionResult?
    @State private var activeAction: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(ext.name, systemImage: ext.icon ?? "puzzlepiece").font(.system(size: 13, weight: .semibold))
                Spacer()
                if let d = ext.description { Text(d).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1) }
            }

            if !mgr.hasAllSecrets(ext) {
                HStack {
                    Image(systemName: "key.fill").foregroundStyle(.orange)
                    Text("API actions need \((ext.secrets ?? []).map(\.label).joined(separator: ", ")) in Settings.")
                        .font(.system(size: 11))
                    Spacer()
                    Button("Settings") { NotchController.shared.collapse(); SettingsWindow.show(tab: .extensions) }
                        .buttonStyle(.haloGlass)
                }
                .padding(8).haloCard()
            }

            if let w = ext.widget, let text = mgr.widgetText[ext.id] {
                VStack(alignment: .leading, spacing: 2) {
                    if let t = w.title { Text(t).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary) }
                    Text(text).font(.system(size: 11)).lineLimit(3)
                }
                .padding(8).frame(maxWidth: .infinity, alignment: .leading).haloCard()
            }

            if ext.actions.contains(where: { $0.input != nil }) {
                HStack(spacing: 6) {
                    TextField(ext.actions.first(where: { $0.input != nil })?.input ?? "Input", text: $input, axis: .vertical)
                        .textFieldStyle(.plain).lineLimit(1...3)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .haloGlass(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Button { input = NSPasteboard.general.string(forType: .string) ?? input } label: {
                        Image(systemName: "doc.on.clipboard")
                    }
                    .buttonStyle(.haloGlass).help("Use clipboard")
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                GlassGroup(spacing: 6) {
                    HStack(spacing: 6) {
                        ForEach(ext.actions) { a in
                            Button { run(a) } label: {
                                HStack(spacing: 5) {
                                    if mgr.running.contains("\(ext.id)/\(a.id)") { ProgressView().controlSize(.mini) }
                                    else { Image(systemName: a.icon ?? "bolt") }
                                    Text(a.title)
                                }
                            }
                            .buttonStyle(.haloGlass)
                            .disabled(a.input != nil && input.isEmpty && a.run.type != "open")
                        }
                    }
                    .padding(2).padding(.trailing, 24)
                }
            }
            .mask(LinearGradient(stops: [.init(color: .white, location: 0.94), .init(color: .clear, location: 1)],
                                 startPoint: .leading, endPoint: .trailing))

            ZStack(alignment: .topTrailing) {
                ScrollView {
                    Text(output?.output ?? "Results show here.")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(output?.isError == true ? Color.orange : (output == nil ? .secondary : .primary))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                if let out = output?.output, !out.isEmpty {
                    Button {
                        ClipboardStore.shared.addAndCopy(text: out)
                        NotchState.shared.showToast(icon: "checkmark.circle", title: "Result copied", seconds: 1.5)
                    } label: { Image(systemName: "doc.on.doc") }
                    .buttonStyle(.haloGlass).padding(6)
                }
            }
            .frame(maxHeight: .infinity)
            .haloCard()
        }
    }

    private func run(_ a: ExtAction) {
        activeAction = a.id
        Task {
            let r = await mgr.run(ext, a, input: input)
            output = r
        }
    }
}
