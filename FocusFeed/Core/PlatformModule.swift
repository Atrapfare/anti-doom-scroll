import Foundation

/// Alle unterstützten Plattformen. Neue Plattform (z. B. Reddit, X) hinzufügen:
/// 1. hier einen `case` ergänzen,
/// 2. ein `PlatformModule` in `FocusFeed/Platforms/<Name>/` anlegen,
/// 3. eine Selektor-Datei `<name>.selectors.js` in `FocusFeed/WebScripts/` anlegen,
/// 4. das Modul in `Platforms.all` eintragen und ggf. Einstellungen in `FilterSettings` ergänzen.
enum PlatformID: String, CaseIterable, Identifiable, Codable {
    case instagram
    case youtube

    var id: String { rawValue }
}

/// Eine URL-Regel: Pfad (+ Query) einer Plattform-URL, die blockiert oder umgeleitet wird.
///
/// Das `pattern` ist ein regulärer Ausdruck, der gegen `pfad + "?" + query` geprüft wird
/// (z. B. `/reels/` oder `/?variant=following`). Er wird **sowohl** in Swift
/// (`NSRegularExpression`, für echte Navigationen) **als auch** in JavaScript (`RegExp`, für
/// SPA-Navigationen via `history.pushState`) verwendet – daher nur Syntax benutzen, die beide
/// verstehen (keine Lookbehinds, keine benannten Gruppen).
struct URLRule {
    /// Muss zur Regel-ID in der Selektor-Datei passen (für Debug-Zähler und Meldungen).
    let id: String
    /// Kurzer Name für die Meldung „Blockiert: <label>“.
    let label: String
    let pattern: String
    /// Wenn gesetzt, wird nicht blockiert, sondern auf diesen Pfad umgeleitet.
    let redirectPath: String?
    /// Wenn `true`, bleibt die WebView auf der aktuellen Seite (nur Meldung, kein Neuladen).
    let staysOnPage: Bool
    /// Ob die Regel bei den aktuellen Einstellungen aktiv ist.
    let isActive: (FilterSettings) -> Bool

    let regex: NSRegularExpression

    init(
        id: String,
        label: String,
        pattern: String,
        redirectPath: String? = nil,
        staysOnPage: Bool = false,
        isActive: @escaping (FilterSettings) -> Bool
    ) {
        self.id = id
        self.label = label
        self.pattern = pattern
        self.redirectPath = redirectPath
        self.staysOnPage = staysOnPage
        self.isActive = isActive
        // Ein ungültiges Muster ist ein Programmierfehler und fällt sofort in den Unit-Tests auf.
        self.regex = try! NSRegularExpression(pattern: pattern)
    }

    func matches(_ target: String) -> Bool {
        regex.firstMatch(in: target, range: NSRange(target.startIndex..., in: target)) != nil
    }
}

/// Gemeinsames Protokoll aller Plattform-Module.
protocol PlatformModule {
    var id: PlatformID { get }
    var displayName: String { get }
    /// SF-Symbol für die Tab-Bar.
    var systemImage: String { get }
    /// Basis-URL der mobilen Web-Version, z. B. https://www.instagram.com
    var baseURL: URL { get }
    /// Hosts (inkl. Subdomains), die zur Plattform gehören. Nur auf diesen greifen die URL-Regeln.
    var hostSuffixes: [String] { get }
    /// Zusätzliche Hosts, die in der WebView bleiben dürfen (Login-Anbieter, Consent-Seiten …).
    var auxiliaryHostSuffixes: [String] { get }
    /// Name der Selektor-Datei in `WebScripts/` ohne Endung, z. B. "instagram.selectors".
    var selectorsResourceName: String { get }
    /// Alle URL-Regeln der Plattform (aktiv oder nicht).
    var urlRules: [URLRule] { get }

    /// Startseite (Pfad + Query) abhängig von den Einstellungen, z. B. "/direct/inbox/".
    func startPath(settings: FilterSettings) -> String
    /// Welche Regeln der Selektor-Datei aktiv sind (Regel-ID → an/aus).
    func ruleStates(settings: FilterSettings) -> [String: Bool]
    /// Maximale Anzahl Beiträge im Feed, 0 = unbegrenzt.
    func feedLimit(settings: FilterSettings) -> Int
    /// Cookies, die vor dem ersten Laden gesetzt werden (z. B. Sprache), falls noch nicht vorhanden.
    func defaultCookies() -> [HTTPCookie]
}

extension PlatformModule {
    func startURL(settings: FilterSettings) -> URL {
        URL(string: startPath(settings: settings), relativeTo: baseURL)!.absoluteURL
    }

    func url(forPath path: String) -> URL? {
        URL(string: path, relativeTo: baseURL)?.absoluteURL
    }

    func activeURLRules(settings: FilterSettings) -> [URLRule] {
        urlRules.filter { $0.isActive(settings) }
    }

    func defaultCookies() -> [HTTPCookie] { [] }
}

/// Registry aller Plattform-Module.
enum Platforms {
    static let all: [PlatformID: PlatformModule] = [
        .instagram: InstagramModule(),
        .youtube: YouTubeModule(),
    ]

    static func module(for id: PlatformID) -> PlatformModule {
        all[id]!
    }
}

/// Hilfsfunktion: Gehört `host` zu einer der Domains (exakt oder als Subdomain)?
func hostMatches(_ host: String, suffixes: [String]) -> Bool {
    let lowered = host.lowercased()
    return suffixes.contains { suffix in
        lowered == suffix || lowered.hasSuffix("." + suffix)
    }
}
