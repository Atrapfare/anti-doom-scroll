import XCTest
@testable import FocusFeed

final class URLBlockerTests: XCTestCase {
    private let instagram = InstagramModule()
    private let youtube = YouTubeModule()

    private func ig(_ path: String) -> URL { URL(string: "https://www.instagram.com" + path)! }
    private func yt(_ path: String) -> URL { URL(string: "https://m.youtube.com" + path)! }

    private func igSettings(_ change: (inout InstagramSettings) -> Void = { _ in }) -> FilterSettings {
        var s = FilterSettings.default
        change(&s.instagram)
        return s
    }

    private func ytSettings(_ change: (inout YouTubeSettings) -> Void = { _ in }) -> FilterSettings {
        var s = FilterSettings.default
        change(&s.youtube)
        return s
    }

    // MARK: - target(of:)

    func testTargetKeepsTrailingSlashAndQuery() {
        XCTAssertEqual(URLBlocker.target(of: ig("/reels/")), "/reels/")
        XCTAssertEqual(URLBlocker.target(of: ig("/?variant=following")), "/?variant=following")
        XCTAssertEqual(URLBlocker.target(of: URL(string: "https://www.instagram.com")!), "/")
        XCTAssertEqual(URLBlocker.target(of: yt("/watch?v=abc&t=10")), "/watch?v=abc&t=10")
    }

    // MARK: - Instagram

    func testInstagramReelsBlocked() {
        let s = igSettings()
        XCTAssertEqual(URLBlocker.evaluate(ig("/reels/"), module: instagram, settings: s)?.ruleID, "reels")
        XCTAssertEqual(URLBlocker.evaluate(ig("/reels/C1234abc/"), module: instagram, settings: s)?.ruleID, "reels")
        XCTAssertEqual(URLBlocker.evaluate(ig("/reels"), module: instagram, settings: s)?.ruleID, "reels")
        XCTAssertEqual(URLBlocker.evaluate(ig("/someone/reels/"), module: instagram, settings: s)?.ruleID, "reels")
        XCTAssertEqual(URLBlocker.evaluate(URL(string: "https://instagram.com/reels/")!, module: instagram, settings: s)?.ruleID, "reels")
    }

    func testInstagramSingleReelAndNormalPagesAllowed() {
        let s = igSettings()
        XCTAssertNil(URLBlocker.evaluate(ig("/reel/C1234abc/"), module: instagram, settings: s), "Einzelne Reels (z. B. aus DMs) bleiben erlaubt")
        XCTAssertNil(URLBlocker.evaluate(ig("/"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/direct/inbox/"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/direct/t/123456/"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/p/Cabc123/"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/reelsfan/"), module: instagram, settings: s), "Profil mit 'reels' im Namen")
        XCTAssertNil(URLBlocker.evaluate(ig("/some.user/"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/accounts/edit/"), module: instagram, settings: s))
    }

    func testInstagramReelsAllowedWhenDisabled() {
        let s = igSettings { $0.blockReels = false }
        XCTAssertNil(URLBlocker.evaluate(ig("/reels/"), module: instagram, settings: s))
    }

    func testInstagramExplore() {
        let s = igSettings()
        XCTAssertNil(URLBlocker.evaluate(ig("/explore/"), module: instagram, settings: s), "Explore bleibt wegen der Account-Suche erreichbar")
        XCTAssertNil(URLBlocker.evaluate(ig("/explore/search/"), module: instagram, settings: s))
        XCTAssertEqual(URLBlocker.evaluate(ig("/explore/tags/cats/"), module: instagram, settings: s)?.ruleID, "explore")
        XCTAssertEqual(URLBlocker.evaluate(ig("/explore/locations/123/berlin/"), module: instagram, settings: s)?.ruleID, "explore")
        XCTAssertNil(URLBlocker.evaluate(ig("/explore/tags/cats/"), module: instagram, settings: igSettings { $0.blockExplore = false }))
    }

    func testInstagramSuggestedPeople() {
        XCTAssertEqual(URLBlocker.evaluate(ig("/explore/people/"), module: instagram, settings: igSettings())?.ruleID, "suggested")
        XCTAssertNil(URLBlocker.evaluate(ig("/explore/people/"), module: instagram, settings: igSettings { $0.blockSuggested = false }))
    }

    func testInstagramStories() {
        XCTAssertNil(URLBlocker.evaluate(ig("/stories/someone/123/"), module: instagram, settings: igSettings()), "Default: Stories sichtbar")
        XCTAssertEqual(URLBlocker.evaluate(ig("/stories/someone/123/"), module: instagram, settings: igSettings { $0.blockStories = true })?.ruleID, "stories")
    }

    func testInstagramFollowingOnlyRedirectsHome() {
        let s = igSettings { $0.mode = .followingOnly }
        let decision = URLBlocker.evaluate(ig("/"), module: instagram, settings: s)
        XCTAssertEqual(decision?.ruleID, "modeFollowing")
        XCTAssertEqual(decision?.redirectPath, "/?variant=following")
        XCTAssertNotNil(URLBlocker.evaluate(ig("/?hl=en"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/?variant=following"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/?variant=following&hl=en"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/?hl=en&variant=following"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/direct/inbox/"), module: instagram, settings: s))
    }

    func testInstagramMessagesOnly() {
        let s = igSettings { $0.mode = .messagesOnly; $0.blockReels = false }
        let home = URLBlocker.evaluate(ig("/"), module: instagram, settings: s)
        XCTAssertEqual(home?.ruleID, "modeMessages")
        XCTAssertEqual(home?.redirectPath, "/direct/inbox/")
        XCTAssertEqual(URLBlocker.evaluate(ig("/?variant=following"), module: instagram, settings: s)?.ruleID, "modeMessages")
        XCTAssertEqual(URLBlocker.evaluate(ig("/reels/"), module: instagram, settings: s)?.ruleID, "modeMessages", "Reels sind im DM-Modus immer weg")
        XCTAssertNil(URLBlocker.evaluate(ig("/direct/inbox/"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/direct/t/123/"), module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(ig("/someone/"), module: instagram, settings: s), "Profile bleiben erreichbar")
    }

    // MARK: - YouTube

    func testYouTubeShorts() {
        let s = ytSettings()
        XCTAssertEqual(URLBlocker.evaluate(yt("/shorts/abc123"), module: youtube, settings: s)?.ruleID, "shorts")
        XCTAssertEqual(URLBlocker.evaluate(yt("/shorts"), module: youtube, settings: s)?.ruleID, "shorts")
        XCTAssertEqual(URLBlocker.evaluate(URL(string: "https://www.youtube.com/shorts/abc")!, module: youtube, settings: s)?.ruleID, "shorts")
        XCTAssertNil(URLBlocker.evaluate(yt("/shorts/abc"), module: youtube, settings: ytSettings { $0.blockShorts = false }))
    }

    func testYouTubeHomeRedirectsToSubscriptions() {
        let s = ytSettings()
        let decision = URLBlocker.evaluate(yt("/"), module: youtube, settings: s)
        XCTAssertEqual(decision?.ruleID, "homeFeed")
        XCTAssertEqual(decision?.redirectPath, "/feed/subscriptions")
        XCTAssertNotNil(URLBlocker.evaluate(yt("/?hl=en"), module: youtube, settings: s))
        XCTAssertNotNil(URLBlocker.evaluate(yt("/feed/trending"), module: youtube, settings: s))
        XCTAssertNil(URLBlocker.evaluate(yt("/"), module: youtube, settings: ytSettings { $0.blockHomeFeed = false }))
    }

    func testYouTubeNormalPagesAllowed() {
        let s = ytSettings()
        XCTAssertNil(URLBlocker.evaluate(yt("/watch?v=dQw4w9WgXcQ"), module: youtube, settings: s))
        XCTAssertNil(URLBlocker.evaluate(yt("/results?search_query=swift"), module: youtube, settings: s))
        XCTAssertNil(URLBlocker.evaluate(yt("/feed/subscriptions"), module: youtube, settings: s))
        XCTAssertNil(URLBlocker.evaluate(yt("/feed/library"), module: youtube, settings: s))
        XCTAssertNil(URLBlocker.evaluate(yt("/@somechannel"), module: youtube, settings: s))
        XCTAssertNil(URLBlocker.evaluate(yt("/@somechannel/videos"), module: youtube, settings: s))
        XCTAssertNil(URLBlocker.evaluate(yt("/shortsfan"), module: youtube, settings: s))
    }

    // MARK: - Fremde Hosts

    func testOtherHostsAreNeverBlocked() {
        let s = FilterSettings.default
        XCTAssertNil(URLBlocker.evaluate(URL(string: "https://example.com/reels/")!, module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(URL(string: "https://notinstagram.com/reels/")!, module: instagram, settings: s))
        XCTAssertNil(URLBlocker.evaluate(URL(string: "https://www.instagram.com/reels/")!, module: youtube, settings: s))
    }

    // MARK: - Startseiten dürfen nie blockiert sein (sonst Endlosschleife)

    func testStartPagesAreNeverBlocked() {
        for module in Platforms.all.values {
            for mode in InstagramMode.allCases {
                for flag in [true, false] {
                    var s = FilterSettings.default
                    s.instagram.mode = mode
                    s.instagram.blockReels = flag
                    s.instagram.blockExplore = flag
                    s.instagram.blockSuggested = flag
                    s.instagram.blockStories = flag
                    s.youtube.blockHomeFeed = flag
                    s.youtube.blockShorts = flag
                    let start = module.startURL(settings: s)
                    XCTAssertNil(URLBlocker.evaluate(start, module: module, settings: s),
                                 "Startseite \(start) ist blockiert (\(module.displayName), Modus \(mode), flag \(flag))")
                }
            }
        }
    }

    func testRedirectTargetsAreNeverBlocked() {
        for module in Platforms.all.values {
            for mode in InstagramMode.allCases {
                var s = FilterSettings.default
                s.instagram.mode = mode
                for rule in module.activeURLRules(settings: s) {
                    guard let redirect = rule.redirectPath, let url = module.url(forPath: redirect) else { continue }
                    XCTAssertNil(URLBlocker.evaluate(url, module: module, settings: s),
                                 "Umleitungsziel \(redirect) der Regel \(rule.id) ist selbst blockiert")
                }
            }
        }
    }
}

final class NavigationPolicyTests: XCTestCase {
    func testClassification() {
        let ig = InstagramModule()
        let yt = YouTubeModule()
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "https://www.instagram.com/")!, module: ig), .platform)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "https://l.instagram.com/?u=x")!, module: ig), .platform)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "https://scontent.cdninstagram.com/x.jpg")!, module: ig), .auxiliary)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "https://example.com/")!, module: ig), .external)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "instagram://user?username=x")!, module: ig), .appRedirect)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "https://apps.apple.com/app/id389801252")!, module: ig), .appRedirect)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "itms-apps://itunes.apple.com/app/x")!, module: ig), .appRedirect)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "about:blank")!, module: ig), .webInternal)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "mailto:a@b.c")!, module: ig), .systemLink)

        XCTAssertEqual(NavigationPolicy.classify(URL(string: "https://m.youtube.com/watch?v=x")!, module: yt), .platform)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "https://youtu.be/x")!, module: yt), .platform)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "https://accounts.google.com/signin")!, module: yt), .auxiliary)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "vnd.youtube://watch?v=x")!, module: yt), .appRedirect)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "youtube://x")!, module: yt), .appRedirect)
        XCTAssertEqual(NavigationPolicy.classify(URL(string: "https://www.instagram.com/")!, module: yt), .external)
    }
}

final class DeepLinkTests: XCTestCase {
    func testParse() {
        XCTAssertEqual(DeepLink.parse(URL(string: "focusfeed://instagram")!), .platform(.instagram, path: nil))
        XCTAssertEqual(DeepLink.parse(URL(string: "focusfeed://youtube/")!), .platform(.youtube, path: nil))
        XCTAssertEqual(DeepLink.parse(URL(string: "focusfeed://instagram/direct/inbox/")!), .platform(.instagram, path: "/direct/inbox/"))
        XCTAssertEqual(DeepLink.parse(URL(string: "focusfeed://youtube/results?search_query=x")!), .platform(.youtube, path: "/results?search_query=x"))
        XCTAssertEqual(DeepLink.parse(URL(string: "focusfeed://settings")!), .settings)
        XCTAssertEqual(DeepLink.parse(URL(string: "focusfeed://stats")!), .stats)
        XCTAssertEqual(DeepLink.parse(URL(string: "FocusFeed://Instagram")!), .platform(.instagram, path: nil))
        XCTAssertNil(DeepLink.parse(URL(string: "focusfeed://tiktok")!))
        XCTAssertNil(DeepLink.parse(URL(string: "https://instagram.com")!))
    }
}
