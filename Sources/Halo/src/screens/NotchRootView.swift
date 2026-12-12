import SwiftUI

struct NotchRootView: View {
    @EnvironmentObject var state: NotchState

    var body: some View {
        ZStack(alignment: .top) {
            if state.expanded {
                ExpandedView()
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.4, anchor: .top).combined(with: .opacity),
                        removal: .scale(scale: 0.6, anchor: .top).combined(with: .opacity)))
            } else {
                CollapsedView()
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .preferredColorScheme(.dark)
    }
}

// MARK: - Closed

struct CollapsedView: View {
    @EnvironmentObject var state: NotchState
    @ObservedObject private var ask = AskSession.shared

    var body: some View {
        let ns = state.notchSize
        let toast = state.toast
        let working = ask.task != nil
        let w = ns.width + (toast != nil ? 260 : working ? 76 : state.hovering ? 16 : 0)
        let h = toast != nil ? ns.height + 38 : (state.hovering ? ns.height + 4 : ns.height)

        ZStack(alignment: .bottom) {
            if state.hasNotch || toast != nil {
                NotchShape(topRadius: 6, bottomRadius: toast != nil ? 20 : 12).fill(.black)
            } else {
                Capsule().fill(.clear).haloGlass(Capsule())
            }
            if let toast {
                HStack(spacing: 10) {
                    Image(systemName: toast.icon).font(.system(size: 15, weight: .semibold)).foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(toast.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                        if let b = toast.body { Text(b).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1) }
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .frame(height: 38)
                .transition(.opacity.combined(with: .move(edge: .top)))
            } else if working {
                HStack {
                    Image(systemName: "sparkles").foregroundStyle(.mint)
                    Spacer()
                    ProgressView().controlSize(.mini)
                }
                .frame(height: ns.height)
                .padding(.horizontal, 16)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Waiting for an answer")
            }
        }
        .frame(width: w, height: h)
        .contentShape(Rectangle())
        .onTapGesture { NotchController.shared.expand(tab: toast?.tab ?? (working ? .ask : nil)) }
        .animation(.spring(response: 0.32, dampingFraction: 0.88), value: working)
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: state.hovering)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: toast)
    }
}

// MARK: - Open

struct ExpandedView: View {
    @EnvironmentObject var state: NotchState
    @State private var dropTargeted = false

    var body: some View {
        let size = NotchController.expandedSize
        let accent: Color = switch state.tab {
        case .clipboard: Color(red: 0.42, green: 0.77, blue: 1)
        case .shelf: Color(red: 1, green: 0.69, blue: 0.39)
        case .ask: .mint
        case .extensions: Color(red: 0.75, green: 0.64, blue: 1)
        }
        NotchPanelTemplate(size: size, accent: accent, notchSize: state.hasNotch ? state.notchSize : nil) {
            header
        } content: {
            switch state.tab {
            case .clipboard: ClipboardView()
            case .shelf: ShelfView(dropTargeted: dropTargeted)
            case .ask: AskView()
            case .extensions: ExtensionsView()
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { providers in
            state.tab = .shelf
            for p in providers {
                _ = p.loadObject(ofClass: URL.self) { url, _ in
                    if let url { DispatchQueue.main.async { ShelfStore.shared.add(urls: [url]) } }
                }
            }
            return true
        }
        .onChange(of: dropTargeted) { _, on in if on { state.tab = .shelf } }
    }

    private var header: some View {
        let notchW = state.hasNotch ? state.notchSize.width : 0
        return HStack(spacing: 0) {
            GlassGroup(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(NotchState.Tab.allCases) { t in
                        Button {
                            if t == .ask { NotchController.shared.panel.makeKeyAndOrderFront(nil) }
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { state.tab = t }
                        } label: {
                            Label(t.title, systemImage: t.icon)
                                .labelStyle(.iconOnly)
                                .font(.system(size: 13, weight: .semibold))
                                .frame(width: 30, height: 24)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(state.tab == t ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .background(.white.opacity(state.tab == t ? 0.12 : 0), in: Capsule())
                        .accessibilityAddTraits(state.tab == t ? .isSelected : [])
                        .help(t.title)
                    }
                }
            }
            Text(state.tab.title).font(.system(size: 12, weight: .semibold, design: .rounded)).padding(.leading, 10)
            Spacer(minLength: notchW + 8)
            HStack(spacing: 6) {
                HeaderIconButton(icon: "viewfinder", help: "Capture area") { ShelfStore.shared.captureArea() }
                HeaderIconButton(icon: "record.circle", help: "Record screen") { NotchController.shared.collapse(); ShelfStore.shared.openRecorder() }
                HeaderIconButton(icon: "gearshape", help: "Settings") { NotchController.shared.collapse(); SettingsWindow.show() }
            }
        }
        .frame(height: max(state.notchSize.height, 36))
    }

}
