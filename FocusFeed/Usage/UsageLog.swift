import Foundation

/// Lokale Nutzungsstatistik: Sekunden pro Tag und Plattform. Reines Datenmodell (testbar).
///
/// Wird nur in UserDefaults gespeichert, nie übertragen.
struct UsageLog: Codable, Equatable {
    /// "yyyy-MM-dd" → PlatformID.rawValue → Sekunden
    var days: [String: [String: Double]] = [:]

    /// Wie viele Tage aufbewahrt werden.
    static let retentionDays = 90

    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    mutating func add(seconds: Double, platform: PlatformID, on date: Date, calendar: Calendar = .current) {
        guard seconds > 0 else { return }
        let key = Self.dayKey(for: date, calendar: calendar)
        days[key, default: [:]][platform.rawValue, default: 0] += seconds
    }

    func seconds(platform: PlatformID, on date: Date, calendar: Calendar = .current) -> Double {
        days[Self.dayKey(for: date, calendar: calendar)]?[platform.rawValue] ?? 0
    }

    func totalSeconds(on date: Date, calendar: Calendar = .current) -> Double {
        days[Self.dayKey(for: date, calendar: calendar)]?.values.reduce(0, +) ?? 0
    }

    /// Die letzten `count` Tage (ältester zuerst), inklusive heute.
    func lastDays(_ count: Int, until date: Date = Date(), calendar: Calendar = .current) -> [(date: Date, seconds: [PlatformID: Double])] {
        let today = calendar.startOfDay(for: date)
        return (0..<count).reversed().compactMap { offset -> (date: Date, seconds: [PlatformID: Double])? in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            var perPlatform: [PlatformID: Double] = [:]
            for platform in PlatformID.allCases {
                perPlatform[platform] = seconds(platform: platform, on: day, calendar: calendar)
            }
            return (date: day, seconds: perPlatform)
        }
    }

    /// Entfernt Einträge, die älter als `retentionDays` sind.
    mutating func prune(now: Date = Date(), calendar: Calendar = .current) {
        guard let cutoff = calendar.date(byAdding: .day, value: -Self.retentionDays, to: calendar.startOfDay(for: now)) else { return }
        let cutoffKey = Self.dayKey(for: cutoff, calendar: calendar)
        // "yyyy-MM-dd" ist lexikografisch sortierbar.
        days = days.filter { $0.key >= cutoffKey }
    }

    /// Ob das Tageslimit (Minuten, 0 = aus) erreicht ist.
    func isLimitReached(platform: PlatformID, limitMinutes: Int, on date: Date, calendar: Calendar = .current) -> Bool {
        guard limitMinutes > 0 else { return false }
        return seconds(platform: platform, on: date, calendar: calendar) >= Double(limitMinutes * 60)
    }
}
