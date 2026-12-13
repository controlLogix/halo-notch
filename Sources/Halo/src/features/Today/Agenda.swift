import AppKit
import EventKit

struct Appointment: Identifiable {
    let id: String
    let title: String
    let source: String
    let start: Date
    let end: Date
    let allDay: Bool
    let meeting: URL?

    static func provider(_ url: URL) -> String? {
        guard url.scheme?.lowercased() == "https", let host = url.host?.lowercased(),
              url.user == nil, url.password == nil, url.port == nil || url.port == 443,
              url.path.count > 1 else { return nil }
        if host == "meet.google.com" { return "Meet" }
        if ["teams.microsoft.com", "teams.live.com", "teams.cloud.microsoft"].contains(host) { return "Teams" }
        if host == "zoom.us" || host.hasSuffix(".zoom.us") || host == "zoom.com" || host.hasSuffix(".zoom.com") { return "Zoom" }
        if host == "webex.com" || host.hasSuffix(".webex.com") { return "Webex" }
        return nil
    }

    static func joinURL(in text: String) -> URL? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        return detector.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .compactMap(\.url).first { provider($0) != nil }
    }
}

@MainActor
final class Agenda: ObservableObject {
    static let shared = Agenda()
    private let store = EKEventStore()
    @Published var showCountdown = UserDefaults.standard.bool(forKey: "today.countdown") {
        didSet {
            UserDefaults.standard.set(showCountdown, forKey: "today.countdown")
            refresh()
        }
    }
    @Published private(set) var minutes: Int?
    private var clock: Timer?
    private var observer: NSObjectProtocol?

    private init() {
        guard !Demo.on else { return }
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        clock = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.showCountdown || (NotchState.shared.expanded && NotchState.shared.tab == .today) else { return }
                self.refresh()
            }
        }
        refresh()
    }
    @Published private(set) var calendars: [EKCalendar] = []
    @Published private(set) var events: [Appointment] = []
    @Published private(set) var status = ""
    @Published private(set) var connected = Demo.on
    @Published var day = Date()
    @Published var hidden = Set(UserDefaults.standard.stringArray(forKey: "today.hiddenCalendars") ?? []) {
        didSet {
            if !Demo.on { UserDefaults.standard.set(Array(hidden), forKey: "today.hiddenCalendars") }
            refresh()
        }
    }

    func connect() async {
        guard !Demo.on else { return }
        do {
            if try await store.requestFullAccessToEvents() {
                UserDefaults.standard.set(true, forKey: "today.connected")
            }
            refresh()
        } catch { status = "Calendar access failed. Check Privacy & Security → Calendars." }
    }

    func disconnect() {
        UserDefaults.standard.set(false, forKey: "today.connected")
        minutes = nil
        store.reset()
        connected = false
        events = []
        calendars = []
        status = ""
    }

    func refresh() {
        if Demo.on {
            let start = Calendar.current.startOfDay(for: day)
            events = [("Planning sync", "Work · Microsoft 365", 9, "https://teams.microsoft.com/meet/demo"),
                      ("Design review", "Studio · Google", 11, "https://meet.google.com/demo"),
                      ("Focus block", "Personal · iCloud", 14, "")].map { title, source, hour, url in
                let time = start.addingTimeInterval(Double(hour) * 3600)
                return Appointment(id: title, title: title, source: source, start: time,
                                   end: time.addingTimeInterval(2700), allDay: false, meeting: URL(string: url))
            }
            return
        }
        let auth = EKEventStore.authorizationStatus(for: .event)
        connected = auth == .fullAccess && UserDefaults.standard.bool(forKey: "today.connected")
        guard connected else {
            minutes = nil
            events = []
            calendars = []
            status = auth == .denied || auth == .restricted ? "Allow Halo in Privacy & Security → Calendars." : ""
            return
        }
        calendars = store.calendars(for: .event).sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        let visible = calendars.filter { !hidden.contains($0.calendarIdentifier) }
        guard !visible.isEmpty else {
            minutes = nil
            events = []
            status = calendars.isEmpty ? "Add Google or Exchange in Internet Accounts." : "Select a calendar in Sources."
            return
        }
        status = ""
        let now = Date()
        if showCountdown {
            let predicate = store.predicateForEvents(withStart: now, end: now.addingTimeInterval(1800), calendars: visible)
            let next = store.events(matching: predicate).filter { !$0.isAllDay && $0.status != .canceled && $0.startDate > now }
                .map { $0.startDate.timeIntervalSince(now) }.min()
            minutes = next.map { Int(ceil($0 / 60)) }
        } else { minutes = nil }
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        guard let end = cal.date(byAdding: .day, value: 1, to: start) else { return }
        let query = store.predicateForEvents(withStart: start, end: end, calendars: visible)
        events = store.events(matching: query).filter { $0.status != .canceled && ($0.endDate > now || !cal.isDateInToday(day)) }
            .sorted { $0.startDate < $1.startDate }.map { event in
                let source = event.calendar.source.title + " · " + event.calendar.title
                let fields = [event.url?.absoluteString, event.location, event.notes].compactMap { $0 }.joined(separator: "\n")
                return Appointment(id: event.calendar.calendarIdentifier + event.calendarItemIdentifier + String(event.startDate.timeIntervalSince1970),
                                   title: event.title ?? "Busy", source: source, start: event.startDate, end: event.endDate,
                                   allDay: event.isAllDay, meeting: Appointment.joinURL(in: String(fields.prefix(32000))))
            }
    }
}

struct ChecklistItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var done = false
}
