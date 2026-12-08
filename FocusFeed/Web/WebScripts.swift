import Foundation
import WebKit

/// Die Konfiguration, die als `window.__ffConfig` an die JS-Engine geht.
struct WebFilterConfig: Encodable, Equatable {
    struct JSURLRule: Encodable, Equatable {
        let id: String
        let label: String
        let pattern: String
        let redirect: String?
        let stay: Bool
    }

    let platform: String
    let enabled: [String: Bool]
    let highlight: Bool
    let feedLimit: Int
    let urlRules: [JSURLRule]

    init(module: PlatformModule, settings: FilterSettings) {
        platform = module.id.rawValue
        enabled = module.ruleStates(settings: settings)
        highlight = settings.general.debugHighlight
        feedLimit = module.feedLimit(settings: settings)
        urlRules = module.activeURLRules(settings: settings).map {
            JSURLRule(id: $0.id, label: $0.label, pattern: $0.pattern, redirect: $0.redirectPath, stay: $0.staysOnPage)
        }
    }

    /// JSON-Darstellung; JSON ist gültiges JavaScript und kann direkt eingesetzt werden.
    var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(self), let string = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return string
    }
}

/// Lädt die JS-Dateien aus dem Bundle und baut die WKUserScripts.
enum WebScripts {
    static let messageHandlerName = "focusfeed"

    static func resource(_ name: String) -> String {
        guard let url = Bundle.main.url(forResource: name, withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8)
        else {
            assertionFailure("JS-Ressource fehlt: \(name).js")
            return ""
        }
        return source
    }

    /// documentStart: Config + Selektoren + Engine (CSS + Navigations-Hooks greifen sofort).
    static func documentStartSource(module: PlatformModule, settings: FilterSettings) -> String {
        let config = WebFilterConfig(module: module, settings: settings)
        return """
        window.__ffConfig = \(config.json);
        \(resource(module.selectorsResourceName))
        \(resource("focusfeed-core"))
        """
    }

    /// documentEnd: DOM-Filter + MutationObserver starten.
    static let documentEndSource = "window.__focusfeed && window.__focusfeed.start();"

    @MainActor
    static func install(into controller: WKUserContentController, module: PlatformModule, settings: FilterSettings) {
        controller.removeAllUserScripts()
        // Natives App-Gefühl (kein Zoom, kein Tipp-Blitz, kein Markieren) für jede Plattform.
        controller.addUserScript(WKUserScript(
            source: resource("focusfeed-native"),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        controller.addUserScript(WKUserScript(
            source: documentStartSource(module: module, settings: settings),
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        controller.addUserScript(WKUserScript(
            source: documentEndSource,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))
    }

    /// JS, um geänderte Einstellungen live (ohne Reload) zu übernehmen.
    static func updateConfigCall(module: PlatformModule, settings: FilterSettings) -> String {
        let config = WebFilterConfig(module: module, settings: settings)
        return "window.__focusfeed && window.__focusfeed.updateConfig(\(config.json)); void 0;"
    }
}
