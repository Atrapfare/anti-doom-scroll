import Foundation

/// Misst die Nutzungszeit der aktiven Plattform (Tab sichtbar + App im Vordergrund).
///
/// `tick()` wird jede Sekunde von der RootView aufgerufen. Gespeichert wird alle 15 Sekunden
/// und beim Wechsel in den Hintergrund.
final class UsageTracker: ObservableObject {
    static let storageKey = "focusfeed.usage.v1"

    @Published private(set) var log: UsageLog
    @Published private(set) var activePlatform: PlatformID?
    /// Beginn der aktuellen Session (Tab ununterbrochen aktiv).
    @Published private(set) var sessionStart: Date?

    private var lastTick: Date?
    private var lastSave = Date()
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(UsageLog.self, from: data) {
            log = decoded
        } else {
            log = UsageLog()
        }
        log.prune()
    }

    /// Setzt die gerade sichtbare Plattform (nil = keine, z. B. Einstellungen oder App im Hintergrund).
    func setActive(_ platform: PlatformID?, now: Date = Date()) {
        guard platform != activePlatform else { return }
        tick(now: now)
        activePlatform = platform
        sessionStart = platform == nil ? nil : now
        lastTick = platform == nil ? nil : now
        if platform == nil { save() }
    }

    func tick(now: Date = Date()) {
        guard let platform = activePlatform, let last = lastTick else { return }
        // Max. 5 s pro Tick zählen: Falls der Timer pausiert war, keine Phantom-Zeit.
        let delta = min(max(0, now.timeIntervalSince(last)), 5)
        lastTick = now
        log.add(seconds: delta, platform: platform, on: now)
        if now.timeIntervalSince(lastSave) > 15 { save() }
    }

    func secondsToday(_ platform: PlatformID, now: Date = Date()) -> Double {
        log.seconds(platform: platform, on: now)
    }

    func isLocked(_ platform: PlatformID, settings: FilterSettings, now: Date = Date()) -> Bool {
        log.isLimitReached(platform: platform, limitMinutes: settings.general.dailyLimit(for: platform), on: now)
    }

    func sessionSeconds(now: Date = Date()) -> Double {
        guard let start = sessionStart else { return 0 }
        return max(0, now.timeIntervalSince(start))
    }

    func save() {
        lastSave = Date()
        if let data = try? JSONEncoder().encode(log) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

/// Formatierung von Dauern, z. B. "1:05:12", "12:04", "12 Min".
enum DurationFormat {
    static func clock(_ seconds: Double) -> String {
        let total = Int(seconds)
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }

    static func minutes(_ seconds: Double) -> String {
        let minutes = Int((seconds / 60).rounded(.down))
        if minutes >= 60 {
            return "\(minutes / 60) h \(minutes % 60) Min"
        }
        return "\(minutes) Min"
    }
}
