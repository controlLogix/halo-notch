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

    var body: some View {
        let ns = state.notchSize
        let toast = state.toast
        let w = toast != nil ? ns.width + 260 : (state.hovering ? ns.width + 16 : ns.width)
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
            }
        }
        .frame(width: w, height: h)
        .contentShape(Rectangle())
        .onTapGesture { NotchController.shared.expand(tab: toast?.tab) }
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
        let shape = UnevenRoundedRectangle(topLeadingRadius: 10, bottomLeadingRadius: 30,
                                           bottomTrailingRadius: 30, topTrailingRadius: 10, style: .continuous)
        VStack(spacing: 10) {
            header
            Group {
                switch state.tab {
                case .clipboard: ClipboardView()
                case .shelf: ShelfView(dropTargeted: dropTargeted)
                case .extensions: ExtensionsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 14)
        .frame(width: size.width - 20, height: size.height - 16)
        .background(shape.fill(.black.opacity(0.55)))
        .haloGlass(shape, tint: .black.opacity(0.25))
        .overlay(alignment: .top) {
            // The hardware notch sits here; draw it black so the glass reads as growing out of it.
            if state.hasNotch {
                NotchShape(topRadius: 6, bottomRadius: 12).fill(.black)
                    .frame(width: state.notchSize.width, height: state.notchSize.height)
            }
        }
        .foregroundStyle(.white)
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
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { state.tab = t }
                        } label: {
                            Label(t.title, systemImage: t.icon)
                                .labelStyle(.iconOnly)
                                .font(.system(size: 13, weight: .semibold))
                                .frame(width: 30, height: 24)
                        }
                        .buttonStyle(.plain)
                        .haloGlass(Capsule(), tint: state.tab == t ? Color.accentColor.opacity(0.55) : nil, interactive: true)
                        .help(t.title)
                    }
                }
            }
            Text(state.tab.title).font(.system(size: 12, weight: .semibold)).padding(.leading, 10)
            Spacer(minLength: notchW + 8)
            HStack(spacing: 6) {
                iconButton("viewfinder", "Capture area") { ShelfStore.shared.captureArea() }
                iconButton("record.circle", "Record screen") { NotchController.shared.collapse(); ShelfStore.shared.openRecorder() }
                iconButton("gearshape", "Settings") { NotchController.shared.collapse(); SettingsWindow.show() }
            }
        }
        .frame(height: max(state.notchSize.height, 30))
    }

    private func iconButton(_ icon: String, _ help: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 12, weight: .semibold)).frame(width: 26, height: 24)
        }
        .buttonStyle(.plain)
        .haloGlass(Capsule(), interactive: true)
        .help(help)
    }
}
