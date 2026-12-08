import Foundation

/// Regeln für den Hard Mode: Was gilt als „Lockern“?
///
/// Lockern = irgendeine Änderung, die mehr Ablenkung zulässt. Verschärfen geht immer sofort,
/// Lockern erfordert bei aktivem Hard Mode 60 s Wartezeit + einen abgetippten Satz.
enum HardModePolicy {
    static let waitSeconds = 60
    static let confirmationSentence = "Ich lockere meine Regeln bewusst und nicht aus einem Impuls heraus."

    /// Prüft den abgetippten Satz (Groß-/Kleinschreibung und Mehrfach-Leerzeichen egal).
    static func isConfirmationValid(_ typed: String) -> Bool {
        normalize(typed) == normalize(confirmationSentence)
    }

    private static func normalize(_ text: String) -> String {
        text.lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    /// Ob für die Änderung `old → new` das Hard-Mode-Gate nötig ist.
    static func requiresGate(from old: FilterSettings, to new: FilterSettings) -> Bool {
        old.general.hardMode && !looseningChanges(from: old, to: new).isEmpty
    }

    /// Alle lockernden Änderungen als lesbare Beschreibung. Leer = keine Lockerung.
    static func looseningChanges(from old: FilterSettings, to new: FilterSettings) -> [String] {
        var changes: [String] = []

        func flag(_ name: String, _ oldValue: Bool, _ newValue: Bool) {
            if oldValue && !newValue { changes.append("\(name) wird nicht mehr blockiert") }
        }

        // Instagram
        let oi = old.instagram, ni = new.instagram
        flag("Instagram: Reels", oi.blockReels, ni.blockReels)
        flag("Instagram: Explore", oi.blockExplore, ni.blockExplore)
        flag("Instagram: Vorschläge", oi.blockSuggested, ni.blockSuggested)
        flag("Instagram: Werbung", oi.blockAds, ni.blockAds)
        flag("Instagram: Stories", oi.blockStories, ni.blockStories)
        if oi.feedLimitEnabled && !ni.feedLimitEnabled {
            changes.append("Instagram: Feed-Limit wird ausgeschaltet")
        } else if oi.feedLimitEnabled && ni.feedLimitEnabled && ni.feedLimit > oi.feedLimit {
            changes.append("Instagram: Feed-Limit steigt von \(oi.feedLimit) auf \(ni.feedLimit) Beiträge")
        }
        if ni.mode.strictness < oi.mode.strictness {
            changes.append("Instagram: Modus „\(oi.mode.title)“ → „\(ni.mode.title)“")
        }

        // YouTube
        let oy = old.youtube, ny = new.youtube
        flag("YouTube: Shorts", oy.blockShorts, ny.blockShorts)
        flag("YouTube: Startseiten-Empfehlungen", oy.blockHomeFeed, ny.blockHomeFeed)
        flag("YouTube: Related-Videos", oy.blockRelated, ny.blockRelated)
        flag("YouTube: Autoplay", oy.blockAutoplay, ny.blockAutoplay)
        flag("YouTube: Kommentare", oy.blockComments, ny.blockComments)

        // Allgemein
        for platform in PlatformID.allCases {
            let oldLimit = old.general.dailyLimit(for: platform)
            let newLimit = new.general.dailyLimit(for: platform)
            let name = Platforms.module(for: platform).displayName
            if oldLimit > 0 && newLimit == 0 {
                changes.append("\(name): Tageslimit wird ausgeschaltet")
            } else if oldLimit > 0 && newLimit > oldLimit {
                changes.append("\(name): Tageslimit steigt von \(oldLimit) auf \(newLimit) Minuten")
            }
        }
        if old.general.hardMode && !new.general.hardMode {
            changes.append("Hard Mode wird ausgeschaltet")
        }
        // Hervorheben statt Ausblenden macht gefilterte Inhalte wieder sichtbar.
        if !old.general.debugHighlight && new.general.debugHighlight {
            changes.append("Debug: Gefilterte Inhalte werden sichtbar (Hervorheben)")
        }

        return changes
    }
}
