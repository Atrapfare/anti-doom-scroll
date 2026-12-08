import Foundation

/// YouTube (mobile Web-Version unter m.youtube.com).
///
/// Die DOM-Selektoren stehen in `WebScripts/youtube.selectors.js`.
struct YouTubeModule: PlatformModule {
    let id = PlatformID.youtube
    let displayName = "YouTube"
    let systemImage = "play.rectangle"
    let baseURL = URL(string: "https://m.youtube.com")!
    let hostSuffixes = ["youtube.com", "youtu.be"]
    let auxiliaryHostSuffixes = [
        "google.com",        // Login (accounts.google.com), Consent (consent.google.com)
        "google.de",
        "gstatic.com",
        "googleusercontent.com",
        "youtube-nocookie.com",
        "ytimg.com",
        "googlevideo.com",
    ]
    let selectorsResourceName = "youtube.selectors"

    // MARK: Regel-IDs (müssen zu `id:` in youtube.selectors.js passen)

    enum Rule {
        static let shorts = "shorts"
        static let homeFeed = "homeFeed"
        static let related = "related"
        static let autoplay = "autoplay"
        static let comments = "comments"
        static let appPromo = "appPromo"
    }

    // MARK: URL-Regeln

    let urlRules: [URLRule] = [
        URLRule(id: Rule.shorts, label: "Shorts",
                pattern: #"^/shorts(/|\?|$)"#,
                isActive: { $0.youtube.blockShorts }),

        // Startseite mit Empfehlungen → Abos. Suche bleibt über die Lupe oben erreichbar.
        URLRule(id: Rule.homeFeed, label: "Empfehlungen",
                pattern: #"^/(\?.*)?$"#,
                redirectPath: "/feed/subscriptions",
                isActive: { $0.youtube.blockHomeFeed }),

        // Trends/Explore sind ebenfalls reine Empfehlungsseiten.
        URLRule(id: Rule.homeFeed, label: "Empfehlungen",
                pattern: #"^/(feed/(trending|explore)|gaming)(/|\?|$)"#,
                isActive: { $0.youtube.blockHomeFeed }),
    ]

    func startPath(settings: FilterSettings) -> String {
        settings.youtube.blockHomeFeed ? "/feed/subscriptions?hl=en" : "/?hl=en"
    }

    func ruleStates(settings: FilterSettings) -> [String: Bool] {
        let yt = settings.youtube
        return [
            Rule.shorts: yt.blockShorts,
            Rule.homeFeed: yt.blockHomeFeed,
            Rule.related: yt.blockRelated,
            Rule.autoplay: yt.blockAutoplay,
            Rule.comments: yt.blockComments,
            Rule.appPromo: true,
        ]
    }

    func feedLimit(settings: FilterSettings) -> Int { 0 }

    /// Sprache auf Englisch (`PREF=hl=en`), damit textbasierte Selektoren stabil greifen.
    /// Wird nur gesetzt, wenn noch kein PREF-Cookie existiert (sonst gingen deine YouTube-Prefs verloren).
    func defaultCookies() -> [HTTPCookie] {
        let properties: [HTTPCookiePropertyKey: Any] = [
            .domain: ".youtube.com",
            .path: "/",
            .name: "PREF",
            .value: "hl=en",
            .secure: "TRUE",
            .expires: Date().addingTimeInterval(60 * 60 * 24 * 365),
        ]
        return HTTPCookie(properties: properties).map { [$0] } ?? []
    }
}
