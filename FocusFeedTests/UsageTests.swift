import XCTest
@testable import FocusFeed

final class UsageLogTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return c
    }()

    /// "yyyy-MM-ddTHH:mm:ss" in der Zeitzone des Test-Kalenders.
    private func date(_ string: String) -> Date {
        let parts = string.split(whereSeparator: { "-T:".contains($0) }).compactMap { Int($0) }
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2],
                                        hour: parts[3], minute: parts[4], second: parts[5])
        return calendar.date(from: components)!
    }

    func testAddAndQuery() {
        var log = UsageLog()
        let day = date("2026-12-08T10:00:00")
        log.add(seconds: 90, platform: .instagram, on: day, calendar: calendar)
        log.add(seconds: 30, platform: .instagram, on: day, calendar: calendar)
        log.add(seconds: 60, platform: .youtube, on: day, calendar: calendar)
        XCTAssertEqual(log.seconds(platform: .instagram, on: day, calendar: calendar), 120)
        XCTAssertEqual(log.totalSeconds(on: day, calendar: calendar), 180)
        XCTAssertEqual(log.seconds(platform: .instagram, on: date("2026-12-09T10:00:00"), calendar: calendar), 0)
    }

    func testDayKey() {
        XCTAssertEqual(UsageLog.dayKey(for: date("2026-01-05T23:30:00"), calendar: calendar), "2026-01-05")
    }

    func testLimit() {
        var log = UsageLog()
        let day = date("2026-12-08T10:00:00")
        log.add(seconds: 29 * 60, platform: .instagram, on: day, calendar: calendar)
        XCTAssertFalse(log.isLimitReached(platform: .instagram, limitMinutes: 30, on: day, calendar: calendar))
        log.add(seconds: 60, platform: .instagram, on: day, calendar: calendar)
        XCTAssertTrue(log.isLimitReached(platform: .instagram, limitMinutes: 30, on: day, calendar: calendar))
        XCTAssertFalse(log.isLimitReached(platform: .instagram, limitMinutes: 0, on: day, calendar: calendar), "0 = kein Limit")
        XCTAssertFalse(log.isLimitReached(platform: .instagram, limitMinutes: 30, on: date("2026-12-09T00:01:00"), calendar: calendar), "Neuer Tag, neues Glück")
    }

    func testLastDaysOrderAndPrune() {
        var log = UsageLog()
        let today = date("2026-12-08T12:00:00")
        log.add(seconds: 10, platform: .youtube, on: date("2026-12-02T12:00:00"), calendar: calendar)
        log.add(seconds: 20, platform: .youtube, on: today, calendar: calendar)
        log.add(seconds: 5, platform: .youtube, on: date("2026-01-01T12:00:00"), calendar: calendar)

        let week = log.lastDays(7, until: today, calendar: calendar)
        XCTAssertEqual(week.count, 7)
        XCTAssertEqual(week.first?.seconds[.youtube], 10)
        XCTAssertEqual(week.last?.seconds[.youtube], 20)

        log.prune(now: today, calendar: calendar)
        XCTAssertNil(log.days["2026-01-01"])
        XCTAssertNotNil(log.days["2026-12-02"])
    }
}

final class UsageTrackerTests: XCTestCase {
    func testTrackingOnlyWhileActive() {
        let defaults = UserDefaults(suiteName: "FocusFeedTests.\(UUID().uuidString)")!
        let tracker = UsageTracker(defaults: defaults)
        // Mittags, damit der Test nie über Mitternacht läuft.
        let t0 = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date())!
        tracker.tick(now: t0.addingTimeInterval(10))
        XCTAssertEqual(tracker.secondsToday(.instagram, now: t0), 0)

        tracker.setActive(.instagram, now: t0)
        tracker.tick(now: t0.addingTimeInterval(1))
        tracker.tick(now: t0.addingTimeInterval(2))
        XCTAssertEqual(tracker.secondsToday(.instagram, now: t0), 2, accuracy: 0.01)

        // Großer Sprung (App war pausiert) zählt max. 5 s
        tracker.tick(now: t0.addingTimeInterval(100))
        XCTAssertEqual(tracker.secondsToday(.instagram, now: t0), 7, accuracy: 0.01)

        tracker.setActive(nil, now: t0.addingTimeInterval(101))
        tracker.tick(now: t0.addingTimeInterval(200))
        XCTAssertEqual(tracker.secondsToday(.instagram, now: t0), 8, accuracy: 0.01)
    }
}
