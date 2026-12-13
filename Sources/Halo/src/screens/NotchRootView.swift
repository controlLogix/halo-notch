import SwiftUI

struct NotchRootView: View {
    @EnvironmentObject var state: NotchState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            if state.expanded {
                ExpandedView()
                    .transition(reduceMotion ? .identity : .asymmetric(
                        insertion: .scale(scale: 0.78, anchor: .top).combined(with: .opacity),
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
    @ObservedObject private var agenda = Agenda.shared
    @ObservedObject private var ask = AskSession.shared

    var body: some View {
        let ns = state.notchSize
        let toast = state.toast
        let working = ask.task != nil
        let w = ns.width + (toast != nil ? 260 : state.focus.active ? 142 : working ? 76 : agenda.minutes != nil ? 112 : state.hovering ? 16 : 0)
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
            } else if state.focus.active {
                HStack {
                    Image(systemName: working ? "sparkles" : state.focus.end == nil ? "pause.fill" : "timer")
                    Spacer()
                    TimelineView(.periodic(from: .now, by: 1)) { tick in
                        Text(state.focus.label(at: tick.date)).font(.system(size: 11, weight: .semibold)).monospacedDigit()
                    }
                }
                .foregroundStyle(.mint)
                .padding(.horizontal, 17).frame(height: ns.height)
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
            } else if let minutes = agenda.minutes {
                HStack {
                    Image(systemName: "calendar")
                    Spacer()
                    Text("\(minutes)m").monospacedDigit()
                }
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(HaloDesign.Accent.today)
                .padding(.horizontal, 14).frame(height: ns.height)
                .accessibilityLabel("Next event in \(minutes) minutes")
            }
        }
        .frame(width: w, height: h)
        .contentShape(Rectangle())
        .onTapGesture { NotchController.shared.expand(tab: toast?.tab ?? (working ? .ask : agenda.minutes != nil ? .today : nil)) }
        .animation(.spring(response: 0.32, dampingFraction: 0.88), value: working)
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: state.hovering)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: toast)
    }
}

// MARK: - Open

struct ExpandedView: View {
    @EnvironmentObject var state: NotchState
    @State private var dropTargeted = false
    @Namespace private var rail
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let size = NotchController.expandedSize
        let accent: Color = switch state.tab {
        case .today: HaloDesign.Accent.today
        case .clipboard: HaloDesign.Accent.clipboard
        case .shelf: HaloDesign.Accent.shelf
        case .ask: HaloDesign.Accent.ask
        case .actions: HaloDesign.Accent.actions
        case .extensions: HaloDesign.Accent.extensions
        }
        NotchPanelTemplate(size: size, accent: accent, notchSize: state.hasNotch ? state.notchSize : nil) {
            header
        } content: {
            switch state.tab {
            case .today: TodayView()
            case .clipboard: ClipboardView()
            case .shelf: ShelfView(dropTargeted: dropTargeted)
            case .ask: AskView()
            case .actions: ActionsView()
            case .extensions: ExtensionsView()
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = state.toast, toast.tab == .today || toast.tab == .shelf || toast.tab == .actions || toast.tab == .clipboard || toast.icon == "text.viewfinder" || toast.icon == "checkmark.circle.fill" {
                Label(toast.title, systemImage: toast.icon)
                    .font(.callout.bold()).padding(.horizontal, 16).padding(.vertical, 9)
                    .haloGlass(Capsule()).padding(.bottom, 30).allowsHitTesting(false)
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
        HStack(spacing: 0) {
            HStack(spacing: 2) {
                ForEach(NotchState.Tab.allCases) { tab in
                    let selected = state.tab == tab
                    Button {
                        NotchController.shared.panel.makeKeyAndOrderFront(nil)
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.29)) { state.tab = tab }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.icon)
                            if selected && !state.hasNotch { Text(tab.title).fixedSize() }
                        }
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .padding(.horizontal, selected ? 9 : 7).frame(height: 27)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.white.opacity(0.74)))
                    .background {
                        if selected {
                            Capsule().fill(.tint.opacity(0.2)).matchedGeometryEffect(id: "tab", in: rail)
                        }
                    }
                    .accessibilityLabel(tab.title).accessibilityAddTraits(selected ? .isSelected : [])
                    .help(tab.title)
                }
            }
            .padding(3).haloGlass(Capsule())
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Menu {
                    if state.focus.active {
                        Button(state.focus.end == nil ? "Resume" : "Pause") { state.focus.togglePause() }
                        Button("End timer") { state.focus = FocusCountdown() }
                        Divider()
                    }
                    Button("Start Pomodoro") { state.focus.startPomodoro() }
                    ForEach([5, 15, 25, 50], id: \.self) { minutes in
                        Button("Focus for \(minutes) minutes") { state.focus.start(minutes: minutes) }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: state.focus.active && state.focus.end == nil ? "pause.fill" : "timer")
                        if state.focus.active {
                            TimelineView(.periodic(from: .now, by: 1)) { tick in
                                Text(state.focus.label(at: tick.date)).monospacedDigit()
                            }
                        } else { Text("Focus") }
                    }.font(.system(size: 11, weight: .semibold)).padding(.horizontal, 10).frame(height: 30)
                }
                .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain).fixedSize()
                .haloGlass(Capsule(), tint: state.focus.active ? .mint.opacity(0.3) : nil, interactive: true)
                .help("Focus timer")
                HStack(spacing: 3) {
                    ForEach(state.actions.prefix(2)) { action in
                        HeaderIconButton(icon: action.icon, help: action.title) { action.run(openCamera: CameraWindow.show) }
                    }
                    HeaderIconButton(icon: state.keepOpen ? "pin.fill" : "pin", help: state.keepOpen ? "Unpin panel" : "Keep panel open") { state.keepOpen.toggle() }
                    HeaderIconButton(icon: "gearshape", help: "Settings") { NotchController.shared.collapse(); SettingsWindow.show() }
                }.padding(.horizontal, 6).frame(height: 30).haloGlass(Capsule())
            }
        }
        .frame(height: max(state.notchSize.height, 44))
    }
}
