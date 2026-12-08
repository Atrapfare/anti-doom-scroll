import Foundation

/// Instagram (mobile Web-Version unter www.instagram.com).
///
/// Die DOM-Selektoren stehen in `WebScripts/instagram.selectors.js`.
/// Hier stehen nur die URL-Regeln (Swift + JS) und die Zuordnung Einstellung → Regel.
struct InstagramModule: PlatformModule {
    let id = PlatformID.instagram
    let displayName = "Instagram"
    let systemImage = "camera"
    let baseURL = URL(string: "https://www.instagram.com")!
    let hostSuffixes = ["instagram.com"]
    let auxiliaryHostSuffixes = [
        "cdninstagram.com",
        "facebook.com",      // „Mit Facebook anmelden“ / Accounts Center
        "fbcdn.net",
        "fbsbx.com",
    ]
    let selectorsResourceName = "instagram.selectors"

    // MARK: Regel-IDs (müssen zu `id:` in instagram.selectors.js passen)

    enum Rule {
        static let reels = "reels"
        static let explore = "explore"
        static let suggested = "suggested"
        static let ads = "ads"
        static let stories = "stories"
        static let modeFollowing = "modeFollowing"
        static let modeMessages = "modeMessages"
        static let appPromo = "appPromo"
    }

    // MARK: URL-Regeln

    /// Muster für die Startseite `/` (auch mit Query wie `/?hl=en`).
    static let homePattern = #"^/(\?.*)?$"#
    /// Reels-Tab `/reels/…` und Reels-Tab im Profil `/<name>/reels/`.
    /// Einzelne Reels `/reel/<id>/` (z. B. per DM geschickt) bleiben erlaubt.
    static let reelsPattern = #"^/([^/?]+/)?reels(/|\?|$)"#

    let urlRules: [URLRule] = [
        // Modus „Nur Nachrichten“: Feed und Reels → DMs.
        URLRule(id: Rule.modeMessages, label: "Feed (Nur Nachrichten)",
                pattern: "\(InstagramModule.homePattern)|\(InstagramModule.reelsPattern)",
                redirectPath: "/direct/inbox/",
                isActive: { $0.instagram.mode == .messagesOnly }),

        // Modus „Nur Gefolgte“: Startseite ohne `variant=following` → chronologischer Following-Feed.
        URLRule(id: Rule.modeFollowing, label: "Feed (Nur Gefolgte)",
                pattern: #"^/(\?(?!(.*&)?variant=following).*)?$"#,
                redirectPath: "/?variant=following",
                isActive: { $0.instagram.mode == .followingOnly }),

        URLRule(id: Rule.reels, label: "Reels",
                pattern: InstagramModule.reelsPattern,
                isActive: { $0.instagram.blockReels }),

        // Explore selbst bleibt erreichbar (dort ist die Account-Suche), das Grid wird per CSS
        // ausgeblendet. Hashtag- und Orts-Grids sind reines Explore-Material.
        URLRule(id: Rule.explore, label: "Explore",
                pattern: #"^/explore/(tags|locations|grid)(/|\?|$)"#,
                isActive: { $0.instagram.blockExplore }),

        URLRule(id: Rule.suggested, label: "Vorschläge",
                pattern: #"^/explore/people(/|\?|$)"#,
                isActive: { $0.instagram.blockSuggested }),

        URLRule(id: Rule.stories, label: "Stories",
                pattern: #"^/stories/"#,
                isActive: { $0.instagram.blockStories }),
    ]

    func startPath(settings: FilterSettings) -> String {
        switch settings.instagram.mode {
        case .normal: return "/?hl=en"
        case .followingOnly: return "/?variant=following&hl=en"
        case .messagesOnly: return "/direct/inbox/?hl=en"
        }
    }

    func ruleStates(settings: FilterSettings) -> [String: Bool] {
        let ig = settings.instagram
        return [
            Rule.reels: ig.blockReels || ig.mode == .messagesOnly,
            Rule.explore: ig.blockExplore,
            Rule.suggested: ig.blockSuggested,
            Rule.ads: ig.blockAds,
            Rule.stories: ig.blockStories,
            Rule.modeFollowing: ig.mode == .followingOnly,
            Rule.modeMessages: ig.mode == .messagesOnly,
            Rule.appPromo: true,
        ]
    }

    func feedLimit(settings: FilterSettings) -> Int {
        let ig = settings.instagram
        guard ig.feedLimitEnabled, ig.mode != .messagesOnly else { return 0 }
        return max(1, ig.feedLimit)
    }
}
