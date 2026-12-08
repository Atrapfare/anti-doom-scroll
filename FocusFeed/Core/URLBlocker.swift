import Foundation

/// Ergebnis einer blockierten URL.
struct BlockDecision: Equatable {
    let ruleID: String
    let label: String
    /// Ziel einer Umleitung (Pfad), sonst `nil` → zurück zur Startseite.
    let redirectPath: String?
    /// Nur Meldung anzeigen, Seite nicht verlassen.
    let staysOnPage: Bool
}

/// Reine, testbare URL-Blocklogik (keine Abhängigkeit zu WebKit/UIKit).
enum URLBlocker {
    /// Das, wogegen die Regeln geprüft werden: Pfad + optional "?" + Query.
    /// Trailing Slashes bleiben erhalten (anders als `URL.path`), damit Swift und JS identisch prüfen.
    static func target(of url: URL) -> String {
        let components = URLComponents(url: url, resolvingAgainstBaseURL: true)
        var path = components?.percentEncodedPath ?? url.path
        if path.isEmpty { path = "/" }
        if let query = components?.percentEncodedQuery, !query.isEmpty {
            return path + "?" + query
        }
        return path
    }

    /// Prüft eine URL gegen die aktiven Regeln einer Plattform.
    /// - Returns: `nil`, wenn die URL erlaubt ist (oder gar nicht zur Plattform gehört).
    static func evaluate(_ url: URL, module: PlatformModule, settings: FilterSettings) -> BlockDecision? {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = url.host, hostMatches(host, suffixes: module.hostSuffixes)
        else { return nil }

        let target = target(of: url)
        for rule in module.activeURLRules(settings: settings) where rule.matches(target) {
            return BlockDecision(
                ruleID: rule.id,
                label: rule.label,
                redirectPath: rule.redirectPath,
                staysOnPage: rule.staysOnPage
            )
        }
        return nil
    }
}

/// Wie eine Navigation behandelt wird (unabhängig von den Blockregeln).
enum NavigationClass: Equatable {
    /// Seite der Plattform selbst → Blockregeln prüfen.
    case platform
    /// Erlaubter Fremd-Host (Login, Consent) → in der WebView lassen.
    case auxiliary
    /// Anderer Host → in Safari öffnen.
    case external
    /// about:, blob:, data: … → einfach erlauben.
    case webInternal
    /// mailto:, tel:, sms: → an iOS weitergeben.
    case systemLink
    /// instagram://, youtube://, itms-apps:// … → Weiterleitung in native Apps unterdrücken.
    case appRedirect
}

enum NavigationPolicy {
    /// Hosts, die nie in der WebView geöffnet werden (App-Store-Weiterleitungen).
    static let appStoreHosts = ["apps.apple.com", "itunes.apple.com"]

    static func classify(_ url: URL, module: PlatformModule) -> NavigationClass {
        let scheme = url.scheme?.lowercased() ?? ""
        switch scheme {
        case "http", "https":
            guard let host = url.host else { return .webInternal }
            if hostMatches(host, suffixes: appStoreHosts) { return .appRedirect }
            if hostMatches(host, suffixes: module.hostSuffixes) { return .platform }
            if hostMatches(host, suffixes: module.auxiliaryHostSuffixes) { return .auxiliary }
            return .external
        case "about", "blob", "data", "javascript", "":
            return .webInternal
        case "mailto", "tel", "sms", "facetime":
            return .systemLink
        default:
            return .appRedirect
        }
    }
}

/// Ziel eines `focusfeed://`-Links.
///
/// Unterstützt:
/// - `focusfeed://instagram`, `focusfeed://youtube` → Tab öffnen
/// - `focusfeed://instagram/direct/inbox/` → Tab öffnen und Pfad laden (falls erlaubt)
/// - `focusfeed://settings`, `focusfeed://stats`
enum DeepLink: Equatable {
    case platform(PlatformID, path: String?)
    case settings
    case stats

    static func parse(_ url: URL) -> DeepLink? {
        guard url.scheme?.lowercased() == "focusfeed" else { return nil }
        let host = (url.host ?? "").lowercased()
        switch host {
        case "settings", "einstellungen": return .settings
        case "stats", "statistik": return .stats
        default:
            guard let platform = PlatformID(rawValue: host) else { return nil }
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            var path = components?.percentEncodedPath ?? ""
            if let query = components?.percentEncodedQuery, !query.isEmpty { path += "?" + query }
            return .platform(platform, path: (path.isEmpty || path == "/") ? nil : path)
        }
    }
}
