import Foundation

/// Sammelt Debug-Informationen aus den WebViews: gefilterte Elemente pro Regel, Blockierungen, Logs.
final class DebugStore: ObservableObject {
    struct RuleCount: Identifiable, Equatable {
        let id: String
        let label: String
        let enabled: Bool
        let count: Int
    }

    struct LogEntry: Identifiable {
        let id = UUID()
        let date: Date
        let platform: PlatformID
        let message: String
    }

    @Published private(set) var ruleCounts: [PlatformID: [RuleCount]] = [:]
    @Published private(set) var currentURL: [PlatformID: String] = [:]
    @Published private(set) var blockCounts: [PlatformID: [String: Int]] = [:]
    @Published private(set) var logs: [LogEntry] = []

    private let maxLogs = 100

    func update(platform: PlatformID, rules: [RuleCount], url: String?) {
        if ruleCounts[platform] != rules { ruleCounts[platform] = rules }
        if let url { currentURL[platform] = url }
    }

    func recordBlock(platform: PlatformID, label: String) {
        blockCounts[platform, default: [:]][label, default: 0] += 1
        log(platform: platform, "Blockiert: \(label)")
    }

    func log(platform: PlatformID, _ message: String) {
        logs.insert(LogEntry(date: Date(), platform: platform, message: message), at: 0)
        if logs.count > maxLogs { logs.removeLast(logs.count - maxLogs) }
    }

    func clearLogs() {
        logs.removeAll()
        blockCounts.removeAll()
    }
}
