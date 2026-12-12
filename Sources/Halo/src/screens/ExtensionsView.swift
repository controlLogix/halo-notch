import SwiftUI

struct ExtensionsView: View {
    @ObservedObject var mgr = ExtensionManager.shared
    @State private var selectedID: String?
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var filteredExtensions: [ExtManifest] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return mgr.enabledExtensions }
        return mgr.enabledExtensions.filter { ext in
            ext.name.localizedCaseInsensitiveContains(trimmed)
                || (ext.description?.localizedCaseInsensitiveContains(trimmed) ?? false)
                || ext.actions.contains { $0.title.localizedCaseInsensitiveContains(trimmed) }
        }
    }

    var body: some View {
        let allEnabled = mgr.enabledExtensions
        let exts = filteredExtensions
        let current = exts.first(where: { $0.id == selectedID }) ?? exts.first

        HStack(spacing: 12) {
            sidebar(allEnabled: allEnabled, filtered: exts, current: current)
                .frame(width: 194)

            if let current {
                ExtensionDetail(ext: current)
                    .id(current.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if allEnabled.isEmpty {
                emptyAllState
            } else {
                emptySearchState
            }
        }
        .onKeyPress(.upArrow) {
            moveSelection(in: exts, current: current, delta: -1)
        }
        .onKeyPress(.downArrow) {
            moveSelection(in: exts, current: current, delta: 1)
        }
    }

    private func sidebar(allEnabled: [ExtManifest], filtered: [ExtManifest], current: ExtManifest?) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField("Search extensions", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .focused($searchFocused)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .haloGlass(Capsule(), interactive: true)
            .accessibilityElement(children: .contain)

            // Hidden shortcut button so ⌘F focuses the extension filter from anywhere in this tab.
            Button("") { searchFocused = true }
                .keyboardShortcut("f", modifiers: .command)
                .frame(width: 0, height: 0)
                .opacity(0)
                .accessibilityHidden(true)

            if filtered.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: allEnabled.isEmpty ? "puzzlepiece.extension" : "magnifyingglass")
                        .font(.system(size: 18))
                        .foregroundStyle(.secondary)
                    Text(allEnabled.isEmpty ? "No extensions" : "No matches")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 5) {
                            ForEach(filtered) { ext in
                                let isSelected = ext.id == current?.id
                                let isRunning = mgr.running.contains { $0.hasPrefix("\(ext.id)/") }
                                let needsSecrets = !mgr.hasAllSecrets(ext)
                                Button {
                                    selectedID = ext.id
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: ext.icon ?? "puzzlepiece")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.white.opacity(0.82)))
                                            .frame(width: 22, height: 22)
                                            .background(
                                                (isSelected ? AnyShapeStyle(.tint.opacity(0.22)) : AnyShapeStyle(.white.opacity(0.07))),
                                                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            )
                                        Text(ext.name)
                                            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                                            .foregroundStyle(isSelected ? .white : .white.opacity(0.88))
                                            .lineLimit(1)
                                        Spacer(minLength: 0)
                                        if isRunning {
                                            ProgressView().controlSize(.mini)
                                        } else if needsSecrets {
                                            Image(systemName: "key.fill")
                                                .font(.system(size: 9))
                                                .foregroundStyle(.orange)
                                                .help("Needs API key in Settings")
                                        }
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .haloCard(selected: isSelected)
                                .id(ext.id)
                                .accessibilityLabel(needsSecrets ? "\(ext.name), needs key in Settings" : ext.name)
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
                            }
                        }
                        .padding(2)
                        .padding(.trailing, 4)
                    }
                    .onChange(of: current?.id) { _, id in
                        if let id {
                            withAnimation(.easeOut(duration: 0.14)) { proxy.scrollTo(id) }
                        }
                    }
                }
            }

            Button {
                NotchController.shared.collapse()
                SettingsWindow.show(tab: .extensions)
            } label: {
                Label("Manage", systemImage: "slider.horizontal.3")
                    .font(.system(size: 11, weight: .medium))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.haloGlass)
            .accessibilityLabel("Manage extensions in Settings")
        }
    }

    private var emptyAllState: some View {
        VStack(spacing: 10) {
            Image(systemName: "puzzlepiece.extension")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.tint)
            Text("No extensions turned on")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
            Text("Open Settings › Extensions to turn on built-in or custom tools.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("Open Settings") {
                NotchController.shared.collapse()
                SettingsWindow.show(tab: .extensions)
            }
            .buttonStyle(.haloGlass)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .haloCard()
    }

    private var emptySearchState: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22))
                .foregroundStyle(.secondary)
            Text("No extensions match “\(query)”")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            Button("Clear search") { query = "" }
                .buttonStyle(.haloGlass)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .haloCard()
    }

    private func moveSelection(in exts: [ExtManifest], current: ExtManifest?, delta: Int) -> KeyPress.Result {
        guard !exts.isEmpty else { return .ignored }
        let idx = current.flatMap { c in exts.firstIndex(where: { $0.id == c.id }) } ?? 0
        let next = min(max(idx + delta, 0), exts.count - 1)
        guard next != idx else { return .handled }
        selectedID = exts[next].id
        return .handled
    }
}

private struct ExtensionDetail: View {
    let ext: ExtManifest

    @ObservedObject var mgr = ExtensionManager.shared
    @State private var input = ""
    @State private var output: ActionResult?
    @State private var activeAction: ExtAction?
    @FocusState private var inputFocused: Bool

    private var takesInput: Bool {
        ext.actions.contains { $0.input != nil }
    }

    private var inputPlaceholder: String {
        ext.actions.first(where: { $0.input != nil })?.input ?? "Input"
    }

    private var runningAction: ExtAction? {
        ext.actions.first { mgr.running.contains("\(ext.id)/\($0.id)") }
    }

    private var primaryRunnableAction: ExtAction? {
        // A key press with an empty draft must never dispatch a clipboard or shell action.
        guard !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let first = ext.actions.first(where: { $0.input != nil }), !isActionDisabled(first) else { return nil }
        return first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header

            if !mgr.hasAllSecrets(ext) {
                missingSecretsBanner
            }

            if let w = ext.widget, let text = mgr.widgetText[ext.id] {
                widgetCard(title: w.title, text: text)
            }

            if takesInput {
                inputBar
            }

            actionsGrid

            outputPane

            footerBar
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: ext.icon ?? "puzzlepiece")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.tint)
                .frame(width: 26, height: 26)
                .background(.tint.opacity(0.18), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(ext.name)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                if let d = ext.description, !d.isEmpty {
                    Text(d)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if let runningAction {
                HStack(spacing: 5) {
                    ProgressView().controlSize(.mini)
                    Text(runningAction.title)
                        .font(.system(size: 10, weight: .medium))
                        .lineLimit(1)
                }
                .foregroundStyle(.tint)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.tint.opacity(0.14), in: Capsule())
            } else if let version = ext.version, !version.isEmpty {
                Text("v\(version)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(.white.opacity(0.06), in: Capsule())
            }
        }
    }

    private var missingSecretsBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "key.fill")
                .font(.system(size: 11))
                .foregroundStyle(.orange)
            Text("API actions need \((ext.secrets ?? []).map(\.label).joined(separator: ", ")) in Settings.")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(2)
            Spacer(minLength: 4)
            Button("Settings") {
                NotchController.shared.collapse()
                SettingsWindow.show(tab: .extensions)
            }
            .buttonStyle(.haloGlass)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.orange.opacity(0.28), lineWidth: 0.8)
        )
    }

    private func widgetCard(title: String?, text: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let title, !title.isEmpty {
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            Text(text)
                .font(.system(size: 11))
                .lineLimit(2)
                .textSelection(.enabled)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .haloCard()
    }

    private var inputBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 6) {
                TextField(inputPlaceholder, text: $input, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .lineLimit(1...2)
                    .focused($inputFocused)
                if !input.isEmpty {
                    Button {
                        input = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear input")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .haloGlass(RoundedRectangle(cornerRadius: 12, style: .continuous), interactive: true)

            Button {
                pasteClipboard()
            } label: {
                Image(systemName: "doc.on.clipboard")
            }
            .buttonStyle(.haloGlass)
            .help("Use clipboard")
            .accessibilityLabel("Use clipboard text")
        }
    }

    private var actionsGrid: some View {
        GlassGroup(spacing: 6) {
            FlowLayout(spacing: 6, lineSpacing: 6) {
                ForEach(ext.actions) { action in
                    let isRunning = mgr.running.contains("\(ext.id)/\(action.id)")
                    let disabled = isActionDisabled(action)
                    Button {
                        run(action)
                    } label: {
                        HStack(spacing: 5) {
                            if isRunning {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: action.icon ?? "bolt")
                                    .foregroundStyle(disabled ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
                            }
                            Text(action.title).lineLimit(1)
                        }
                    }
                    .buttonStyle(.haloGlass)
                    .disabled(disabled)
                    .opacity(disabled ? 0.52 : 1)
                    .help(disabled && !isRunning ? "Enter input to run \(action.title)" : action.title)
                    .accessibilityLabel(isRunning ? "Running \(action.title)" : action.title)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var outputPane: some View {
        VStack(spacing: 0) {
            if let runningAction {
                outputStatusBar(
                    icon: nil,
                    tint: AnyShapeStyle(.tint),
                    title: "Running \(runningAction.title)…",
                    showSpinner: true,
                    canRetry: false,
                    copyText: nil
                )
            } else if let result = output {
                let label = activeAction?.title ?? "Result"
                outputStatusBar(
                    icon: result.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill",
                    tint: result.isError ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.tint),
                    title: result.isError ? "\(label) failed" : label,
                    showSpinner: false,
                    canRetry: result.isError && activeAction != nil,
                    copyText: result.output.isEmpty ? nil : result.output
                )
            }

            Group {
                if let result = output {
                    ScrollView {
                        Text(result.output)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(result.isError ? Color.orange : .white.opacity(0.92))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                    }
                } else if let runningAction {
                    VStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text("Running \(runningAction.title)…")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    VStack(spacing: 5) {
                        Image(systemName: "terminal")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.tint.opacity(0.65))
                        Text("Results show here.")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .haloCard()
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(output?.isError == true ? Color.orange.opacity(0.32) : .clear, lineWidth: 1)
        )
    }

    private func outputStatusBar(icon: String?, tint: AnyShapeStyle, title: String, showSpinner: Bool,
                                 canRetry: Bool, copyText: String?) -> some View {
        HStack(spacing: 6) {
            if showSpinner {
                ProgressView().controlSize(.mini)
            } else if let icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 4)
            if canRetry, let action = activeAction {
                Button {
                    run(action)
                } label: {
                    Label("Retry", systemImage: "arrow.clockwise")
                        .font(.system(size: 10, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.orange)
                .disabled(isActionDisabled(action))
            }
            if let copyText {
                Button {
                    ClipboardStore.shared.addAndCopy(text: copyText)
                    NotchState.shared.showToast(icon: "checkmark.circle", title: "Result copied", seconds: 1.5)
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                        .font(.system(size: 10, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("Copy result")
            }
            if !showSpinner && output != nil {
                Button {
                    output = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("Clear result")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.white.opacity(0.035))
        .overlay(alignment: .bottom) {
            Rectangle().fill(.white.opacity(0.06)).frame(height: 0.5)
        }
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            KeyHint(key: "⌘F", action: "search")
            KeyHint(key: "↑↓", action: "switch")
            if let primary = primaryRunnableAction {
                Button {
                    run(primary)
                } label: {
                    KeyHint(key: "⌘↩", action: primary.title)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.return, modifiers: .command)
            }
            Spacer(minLength: 0)
            Text("\(ext.actions.count) \(ext.actions.count == 1 ? "action" : "actions")")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .frame(height: 15)
    }

    private func isActionDisabled(_ action: ExtAction) -> Bool {
        if runningAction != nil { return true }
        return action.input != nil && input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && action.run.type != "open"
    }

    private func pasteClipboard() {
        let board = NSPasteboard.general
        if !ClipboardStore.permitsImport(board.types ?? []) {
            output = ActionResult(output: "Protected clipboard content was skipped.", isError: true)
            activeAction = nil
            return
        }
        if let value = board.string(forType: .string) {
            input = value
        }
    }

    private func run(_ action: ExtAction) {
        guard !isActionDisabled(action) else { return }
        activeAction = action
        output = nil
        Task { [input] in
            let result = await mgr.run(ext, action, input: input)
            output = result
        }
    }
}

/// Wraps action chips cleanly onto multiple lines so no action is ever clipped off-screen.
private struct FlowLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var maxLineWidth: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            lineHeight = max(lineHeight, size.height)
            x += size.width + spacing
            maxLineWidth = max(maxLineWidth, x - spacing)
        }

        return CGSize(width: maxWidth.isFinite ? maxWidth : maxLineWidth, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            lineHeight = max(lineHeight, size.height)
            x += size.width + spacing
        }
    }
}
