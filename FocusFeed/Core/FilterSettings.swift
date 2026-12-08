import Foundation

/// Instagram-Modus.
enum InstagramMode: String, Codable, CaseIterable, Identifiable {
    /// Normaler Feed, gefiltert.
    case normal
    /// Nur Beiträge von Accounts, denen du folgst (chronologisch, `/?variant=following`).
    case followingOnly
    /// Nur Direktnachrichten: Start in den DMs, Feed komplett weg.
    case messagesOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .normal: return "Normal (gefiltert)"
        case .followingOnly: return "Nur Gefolgte"
        case .messagesOnly: return "Nur Nachrichten"
        }
    }

    /// Je höher, desto strenger. Wird vom Hard Mode verwendet.
    var strictness: Int {
        switch self {
        case .normal: return 0
        case .followingOnly: return 1
        case .messagesOnly: return 2
        }
    }
}

struct InstagramSettings: Codable, Equatable {
    var blockReels = true
    var blockExplore = true
    var blockSuggested = true
    var blockAds = true
    /// Default aus = Stories sichtbar.
    var blockStories = false
    var feedLimitEnabled = true
    var feedLimit = 20
    var mode: InstagramMode = .normal
}

struct YouTubeSettings: Codable, Equatable {
    var blockShorts = true
    var blockHomeFeed = true
    var blockRelated = true
    var blockAutoplay = true
    /// Default aus = Kommentare sichtbar.
    var blockComments = false
}

struct GeneralSettings: Codable, Equatable {
    /// Tageslimit in Minuten pro Plattform (Schlüssel = `PlatformID.rawValue`), 0 = kein Limit.
    var dailyLimitMinutes: [String: Int] = [
        PlatformID.instagram.rawValue: 30,
        PlatformID.youtube.rawValue: 30,
    ]
    /// Lockern nur nach 60 s Wartezeit + abgetipptem Satz.
    var hardMode = false
    /// Debug: Gefilterte Elemente rot umranden statt ausblenden.
    var debugHighlight = false

    static let defaultDailyLimit = 30

    func dailyLimit(for platform: PlatformID) -> Int {
        dailyLimitMinutes[platform.rawValue] ?? Self.defaultDailyLimit
    }

    mutating func setDailyLimit(_ minutes: Int, for platform: PlatformID) {
        dailyLimitMinutes[platform.rawValue] = minutes
    }
}

/// Alle Einstellungen der App. Wird als JSON in UserDefaults gespeichert (`SettingsStore`).
struct FilterSettings: Codable, Equatable {
    var instagram = InstagramSettings()
    var youtube = YouTubeSettings()
    var general = GeneralSettings()

    static let `default` = FilterSettings()
}

// MARK: - Tolerantes Decoding
//
// Fehlende Schlüssel (z. B. nach einem Update mit neuen Optionen) fallen auf den Default zurück,
// statt dass alle gespeicherten Einstellungen verloren gehen.

private extension KeyedDecodingContainer {
    func value<T: Decodable>(_ key: Key, default defaultValue: T) -> T {
        (try? decodeIfPresent(T.self, forKey: key)) ?? defaultValue
    }
}

extension InstagramSettings {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = InstagramSettings()
        blockReels = c.value(.blockReels, default: d.blockReels)
        blockExplore = c.value(.blockExplore, default: d.blockExplore)
        blockSuggested = c.value(.blockSuggested, default: d.blockSuggested)
        blockAds = c.value(.blockAds, default: d.blockAds)
        blockStories = c.value(.blockStories, default: d.blockStories)
        feedLimitEnabled = c.value(.feedLimitEnabled, default: d.feedLimitEnabled)
        feedLimit = c.value(.feedLimit, default: d.feedLimit)
        mode = c.value(.mode, default: d.mode)
    }
}

extension YouTubeSettings {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = YouTubeSettings()
        blockShorts = c.value(.blockShorts, default: d.blockShorts)
        blockHomeFeed = c.value(.blockHomeFeed, default: d.blockHomeFeed)
        blockRelated = c.value(.blockRelated, default: d.blockRelated)
        blockAutoplay = c.value(.blockAutoplay, default: d.blockAutoplay)
        blockComments = c.value(.blockComments, default: d.blockComments)
    }
}

extension GeneralSettings {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = GeneralSettings()
        dailyLimitMinutes = c.value(.dailyLimitMinutes, default: d.dailyLimitMinutes)
        hardMode = c.value(.hardMode, default: d.hardMode)
        debugHighlight = c.value(.debugHighlight, default: d.debugHighlight)
    }
}

extension FilterSettings {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        instagram = c.value(.instagram, default: InstagramSettings())
        youtube = c.value(.youtube, default: YouTubeSettings())
        general = c.value(.general, default: GeneralSettings())
    }
}
