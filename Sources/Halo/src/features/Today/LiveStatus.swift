import AppKit
import IOKit.ps

/// Only display state changes. The download watcher is opt-in and never reads file contents.
@MainActor
final class LiveStatus {
    static let shared = LiveStatus()
    private var batteryTimer: Timer?
    private var directorySource: DispatchSourceFileSystemObject?
    private var previous: Power?
    private var files = Set<String>()
    private var pending: DispatchWorkItem?

    struct Power: Equatable {
        let percent: Int
        let charging: Bool
    }

    static func power() -> Power? {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for item in list {
            guard let source = IOPSGetPowerSourceDescription(snapshot, item)?.takeUnretainedValue() as? [String: Any],
                  source[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let capacity = source[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = source[kIOPSMaxCapacityKey] as? Int, maximum > 0 else { continue }
            return Power(percent: capacity * 100 / maximum, charging: source[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue)
        }
        return nil
    }

    func configure() {
        guard !Demo.on else { return }
        batteryTimer?.invalidate()
        directorySource?.cancel()
        directorySource = nil
        pending?.cancel()
        if UserDefaults.standard.bool(forKey: "today.power") {
            previous = Self.power()
            batteryTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.checkBattery() }
            }
        }
        guard UserDefaults.standard.bool(forKey: "today.downloads"),
              let folder = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first else { return }
        let fd = open(folder.path, O_EVTONLY)
        guard fd >= 0, let initial = try? Self.contents(folder) else {
            if fd >= 0 { close(fd) }
            NotchState.shared.showToast(icon: "exclamationmark.triangle", title: "Allow Downloads folder access in Settings")
            return
        }
        files = Set(initial)
        let watcher = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename], queue: .main)
        watcher.setCancelHandler { close(fd) }
        watcher.setEventHandler { [weak self] in
            guard let self else { return }
            pending?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self, let names = try? Self.contents(folder) else { return }
                let current = Set(names)
                let newNames = current.subtracting(files)
                files = current
                guard let name = newNames.sorted().first else { return }
                let url = folder.appendingPathComponent(name)
                NotchState.shared.latestDownload = url
                NotchState.shared.showToast(icon: "arrow.down.circle.fill", title: "New file in Downloads",
                                            body: "Open Shelf to reveal", tab: .shelf)
            }
            pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
        }
        watcher.resume()
        directorySource = watcher
    }

    private static func contents(_ url: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: url.path).filter { name in
            !name.hasPrefix(".") && !["download", "part", "crdownload", "tmp"].contains((name as NSString).pathExtension.lowercased())
        }
    }

    private func checkBattery() {
        guard let value = Self.power() else { return }
        defer { previous = value }
        guard let old = previous else { return }
        if value.charging != old.charging || (!value.charging && old.percent > 20 && value.percent <= 20) {
            NotchState.shared.showToast(icon: value.charging ? "battery.100.bolt" : "battery.25",
                                        title: value.charging ? "Power connected" : "On battery",
                                        body: "\(value.percent)% remaining", tab: .today)
        }
    }
}
