import SwiftUI
import EventKit

struct TodayView: View {
    @ObservedObject private var agenda = Agenda.shared
    @ObservedObject private var media = MediaPanel.shared
    @EnvironmentObject private var state: NotchState
    @State private var page = 0
    @State private var note = Demo.on ? "Collect ideas for next week." : UserDefaults.standard.string(forKey: "today.note") ?? ""
    @State private var tasks = Demo.on ? [ChecklistItem(text: "Review agenda")] :
        (try? JSONDecoder().decode([ChecklistItem].self, from: UserDefaults.standard.data(forKey: "today.tasks") ?? Data())) ?? []
    @State private var draft = ""
    @State private var prompting = false
    @State private var scroll = 0.0
    @State private var speed = 20.0
    @AppStorage("today.artwork") private var artwork = false
    private var accountSettings: URL { URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")! }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(agenda.day, format: .dateTime.month(.wide).year()).font(.headline)
                    Spacer()
                    Button("Today") { agenda.day = Date() }.buttonStyle(.haloGlass)
                    Menu("Sources") {
                        Button("Add Google, Exchange or CalDAV…") { NSWorkspace.shared.open(accountSettings) }
                        Button("Refresh") { agenda.refresh() }
                        Divider()
                        ForEach(agenda.calendars, id: \.calendarIdentifier) { item in
                            let key = item.calendarIdentifier
                            Toggle(item.source.title + " · " + item.title, isOn: Binding(
                                get: { !agenda.hidden.contains(key) },
                                set: { if $0 { agenda.hidden.remove(key) } else { agenda.hidden.insert(key) } }))
                        }
                        if agenda.connected && !Demo.on {
                            Divider()
                            Toggle("30-minute notch countdown", isOn: $agenda.showCountdown)
                            Button("Disconnect calendars") { agenda.disconnect() }
                        }
                    }.fixedSize().disabled(Demo.on)
                }
                days
                if !agenda.connected {
                    VStack(spacing: 9) {
                        Image(systemName: "calendar.badge.plus").font(.title).foregroundStyle(.tint)
                        Text("Bring your calendars together").font(.headline)
                        Text(agenda.status.isEmpty ? "See Microsoft 365, Google and iCloud accounts synced with Calendar." : agenda.status)
                            .multilineTextAlignment(.center).font(.caption).foregroundStyle(.secondary)
                        Button("Connect calendars") { Task { await agenda.connect() } }.buttonStyle(.haloGlassProminent)
                        if !agenda.status.isEmpty {
                            Link("Calendar permissions", destination: URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if agenda.events.isEmpty {
                    Text(agenda.status.isEmpty ? "No upcoming events on this day" : agenda.status)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(agenda.events) { event in
                                HStack(spacing: 10) {
                                    Group {
                                        if event.allDay { Text("All day") }
                                        else { Text(event.start, style: .time) }
                                    }.font(.caption.monospacedDigit()).frame(width: 64, alignment: .leading)
                                    Capsule().fill(.tint).frame(width: 3, height: 30)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(event.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                        Text(event.source).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    Spacer(minLength: 0)
                                    if let url = event.meeting, let provider = Appointment.provider(url) {
                                        Button("Join " + provider) { NSWorkspace.shared.open(url) }
                                            .buttonStyle(.haloGlassProminent).disabled(Demo.on).help(url.host ?? provider)
                                    }
                                }.padding(10).haloCard().help(event.title)
                            }
                        }
                    }
                }
            }.padding(12).frame(maxWidth: .infinity, maxHeight: .infinity).haloCard()
            VStack(spacing: 10) {
                player
                VStack(spacing: 7) {
                    Picker("Workspace", selection: $page) {
                        Text("Notes").tag(0)
                        Text("Tasks").tag(1)
                        Text("Focus").tag(2)
                        Text("Agents").tag(3)
                    }.labelsHidden().pickerStyle(.segmented)
                    if page == 0 { notes }
                    else if page == 1 { checklist }
                    else if page == 2 { focus }
                    else { agents }
                }.padding(10).frame(maxHeight: .infinity).haloCard()
            }.frame(width: 298)
        }
        .task {
            agenda.day = Date()
            agenda.refresh()
            while !Task.isCancelled {
                await media.perform(.status)
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
            }
        }
        .onChange(of: agenda.day) { agenda.refresh() }
        .onChange(of: note) { if !Demo.on { UserDefaults.standard.set(note, forKey: "today.note") } }
        .onChange(of: tasks) { if !Demo.on { UserDefaults.standard.set(try? JSONEncoder().encode(tasks), forKey: "today.tasks") } }
    }

    private var days: some View {
        let calendar = Calendar.current
        let first = calendar.dateInterval(of: .weekOfYear, for: agenda.day)?.start ?? agenda.day
        return HStack(spacing: 3) {
            Button { shift(-7) } label: { Image(systemName: "chevron.left") }.help("Previous week")
            ForEach(0..<7, id: \.self) { offset in
                let day = calendar.date(byAdding: .day, value: offset, to: first) ?? first
                let selected = calendar.isDate(agenda.day, inSameDayAs: day)
                Button { agenda.day = day } label: {
                    VStack(spacing: 5) {
                        Text(day, format: .dateTime.weekday(.abbreviated)).font(.caption2)
                        Text(day, format: .dateTime.day()).font(.headline)
                    }.frame(maxWidth: .infinity).padding(.vertical, 7)
                        .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.white))
                        .haloCard(selected: selected)
                }.accessibilityAddTraits(selected ? .isSelected : [])
            }
            Button { shift(7) } label: { Image(systemName: "chevron.right") }.help("Next week")
        }.buttonStyle(.plain)
    }

    private func shift(_ amount: Int) {
        agenda.day = Calendar.current.date(byAdding: .day, value: amount, to: agenda.day) ?? Date()
    }

    private var player: some View {
        VStack(spacing: 7) {
            HStack {
                ZStack {
                    RoundedRectangle(cornerRadius: 12).fill(HaloDesign.spectrum.opacity(0.6))
                    Image(systemName: "waveform").font(.title2)
                    if artwork, let raw = media.info?.artwork, let url = URL(string: raw),
                       url.scheme == "https", url.host == "i.scdn.co" {
                        AsyncImage(url: url) { image in image.resizable().scaledToFill() } placeholder: { EmptyView() }
                    }
                }.frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 4) {
                    Text(media.info?.title.nonempty ?? (media.player == .system ? "System media" : media.player.rawValue))
                        .font(.headline).lineLimit(1)
                    Text(media.message.nonempty ?? media.info?.artist.nonempty ?? "Control your active player")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer()
                Menu {
                    ForEach(Player.allCases, id: \.self) { source in
                        Button { media.select(source) } label: {
                            if media.player == source { Label(source.rawValue, systemImage: "checkmark") }
                            else { Text(source.rawValue) }
                        }
                    }
                    Divider()
                    Toggle("Fetch covers from Spotify", isOn: $artwork)
                    if media.info?.title.nonempty != nil && media.player != .system {
                        Button("Load synced lyrics (.lrc)…") { media.chooseCaptions() }
                        if !media.captions.isEmpty { Button("Remove lyrics") { media.clearCaptions() } }
                    }
                    if let bundle = media.player.bundle, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
                        Button("Open " + media.player.rawValue) { NSWorkspace.shared.open(url) }
                    }
                } label: { Image(systemName: "airplayaudio") }.menuStyle(.borderlessButton).fixedSize().help("Media source").disabled(Demo.on)
            }
            if !media.captions.isEmpty {
                TimelineView(.periodic(from: .now, by: 0.25)) { tick in
                    Text(media.line(at: tick.date)).font(.caption.bold()).lineLimit(2).foregroundStyle(.tint)
                        .frame(height: 30)
                }
            }
            if let info = media.info, info.duration > 0 {
                ProgressView(value: min(1, max(0, info.position / info.duration))).controlSize(.small)
            }
            HStack(spacing: 25) {
                control(.previous, "backward.fill", "Previous")
                control(.toggle, media.info?.playing == true ? "pause.fill" : "play.fill", "Play or pause")
                control(.next, "forward.fill", "Next")
            }.disabled(Demo.on || media.busy)
        }.padding(12).haloCard()
    }

    private func control(_ command: MediaCommand, _ icon: String, _ name: String) -> some View {
        Button { Task { await media.perform(command) } } label: {
            Image(systemName: icon).frame(width: 22, height: 18)
        }.buttonStyle(.haloGlass).accessibilityLabel(name).help(name)
    }

    private var notes: some View {
        VStack {
            if prompting {
                GeometryReader { frame in
                    Text(note).font(.title3.weight(.medium)).frame(width: frame.size.width, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true).offset(y: -scroll)
                        .background(GeometryReader { size in
                            Color.clear.onReceive(Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()) { _ in
                                scroll = min(scroll + speed / 20, max(0, size.size.height - frame.size.height))
                            }
                        })
                }.clipped()
            } else {
                TextEditor(text: $note).scrollContentBackground(.hidden).accessibilityLabel("Local note")
            }
            HStack {
                if prompting { Slider(value: $speed, in: 5...60).accessibilityLabel("Reading speed") }
                else { Text("Saved locally").font(.caption2).foregroundStyle(.secondary) }
                Spacer()
                Button(prompting ? "Edit" : "Prompter") { scroll = 0; prompting.toggle() }
                    .disabled(note.isEmpty).buttonStyle(.haloGlass)
            }
        }
    }

    private var checklist: some View {
        VStack {
            TextField("New task · Return to add", text: $draft).textFieldStyle(.roundedBorder).onSubmit {
                let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { return }
                tasks.append(ChecklistItem(text: text))
                draft = ""
            }
            ScrollView {
                ForEach($tasks) { $item in
                    HStack {
                        Toggle(item.text, isOn: $item.done).strikethrough(item.done)
                        Spacer()
                        Button { tasks.removeAll { $0.id == item.id } } label: { Image(systemName: "xmark") }
                            .buttonStyle(.plain).help("Delete task")
                    }
                }
            }
        }
    }

    private var agents: some View {
        ScrollView {
            if state.activity.isEmpty {
                Text("Connect a local Claude Code or Codex hook to see status here.").font(.callout)
                Link("Hook setup", destination: URL(string: "https://github.com/controlLogix/halo-notch/blob/main/docs/today.md")!)
            }
            ForEach(state.activity) { entry in
                VStack(alignment: .leading) {
                    HStack {
                        Text(entry.agent).bold()
                        Text(String(entry.id.prefix(5))).foregroundStyle(.secondary)
                        Spacer()
                        Text(entry.status.rawValue.capitalized)
                        Button { state.activity.removeAll { $0.id == entry.id } } label: { Image(systemName: "xmark") }
                            .buttonStyle(.plain).help("Dismiss")
                    }
                    if let progress = entry.progress { ProgressView(value: Double(progress), total: 100) }
                    if entry.status == .waiting { Text("Review the request in your client.").foregroundStyle(.orange) }
                    Text(entry.updated, style: .relative).foregroundStyle(.secondary)
                }.font(.caption).padding(6).haloCard()
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var focus: some View {
        VStack {
            Spacer()
            TimelineView(.periodic(from: .now, by: 1)) { tick in
                Text(state.focus.active ? state.focus.label(at: tick.date) : "25:00").font(.title.bold()).monospacedDigit()
            }
            Text(state.focus.phase).font(.caption)
            if state.focus.active {
                HStack {
                    Button(state.focus.end == nil ? "Resume" : "Pause") { state.focus.togglePause() }
                    Button("End") { state.focus = FocusCountdown() }
                }
            } else {
                Button("Start Pomodoro") { state.focus.startPomodoro() }
            }
            Spacer()
        }.buttonStyle(.haloGlass)
    }
}

private extension String {
    var nonempty: String? { isEmpty ? nil : self }
}
