import XCTest
@testable import FocusFeed

final class HardModePolicyTests: XCTestCase {
    func testTighteningIsNeverLoosening() {
        var old = FilterSettings.default
        old.instagram.blockStories = false
        var new = old
        new.instagram.blockStories = true
        new.youtube.blockComments = true
        new.instagram.feedLimit = 10
        new.instagram.mode = .messagesOnly
        new.general.setDailyLimit(15, for: .instagram)
        new.general.hardMode = true
        XCTAssertTrue(HardModePolicy.looseningChanges(from: old, to: new).isEmpty)
    }

    func testDisablingBlockIsLoosening() {
        let old = FilterSettings.default
        var new = old
        new.instagram.blockReels = false
        XCTAssertEqual(HardModePolicy.looseningChanges(from: old, to: new).count, 1)
    }

    func testEachLooseningIsDetected() {
        let old: FilterSettings = {
            var s = FilterSettings.default
            s.instagram.blockStories = true
            s.youtube.blockComments = true
            s.instagram.mode = .messagesOnly
            s.general.hardMode = true
            return s
        }()
        let changes: [(String, (inout FilterSettings) -> Void)] = [
            ("reels", { $0.instagram.blockReels = false }),
            ("explore", { $0.instagram.blockExplore = false }),
            ("suggested", { $0.instagram.blockSuggested = false }),
            ("ads", { $0.instagram.blockAds = false }),
            ("stories", { $0.instagram.blockStories = false }),
            ("feedLimitOff", { $0.instagram.feedLimitEnabled = false }),
            ("feedLimitUp", { $0.instagram.feedLimit = 50 }),
            ("mode", { $0.instagram.mode = .normal }),
            ("shorts", { $0.youtube.blockShorts = false }),
            ("home", { $0.youtube.blockHomeFeed = false }),
            ("related", { $0.youtube.blockRelated = false }),
            ("autoplay", { $0.youtube.blockAutoplay = false }),
            ("comments", { $0.youtube.blockComments = false }),
            ("limitOff", { $0.general.setDailyLimit(0, for: .youtube) }),
            ("limitUp", { $0.general.setDailyLimit(120, for: .instagram) }),
            ("hardModeOff", { $0.general.hardMode = false }),
            ("highlight", { $0.general.debugHighlight = true }),
        ]
        for (name, apply) in changes {
            var new = old
            apply(&new)
            XCTAssertFalse(HardModePolicy.looseningChanges(from: old, to: new).isEmpty, "\(name) sollte als Lockerung gelten")
            XCTAssertTrue(HardModePolicy.requiresGate(from: old, to: new), "\(name) braucht im Hard Mode das Gate")
        }
    }

    func testFeedLimitIncreaseOnlyCountsWhenEnabled() {
        var old = FilterSettings.default
        old.instagram.feedLimitEnabled = false
        var new = old
        new.instagram.feedLimit = 100
        XCTAssertTrue(HardModePolicy.looseningChanges(from: old, to: new).isEmpty)
    }

    func testNoGateWithoutHardMode() {
        let old = FilterSettings.default
        var new = old
        new.instagram.blockReels = false
        XCTAssertFalse(HardModePolicy.requiresGate(from: old, to: new))
    }

    func testConfirmationSentence() {
        XCTAssertTrue(HardModePolicy.isConfirmationValid(HardModePolicy.confirmationSentence))
        XCTAssertTrue(HardModePolicy.isConfirmationValid("  " + HardModePolicy.confirmationSentence.lowercased() + " "))
        XCTAssertFalse(HardModePolicy.isConfirmationValid("Ich lockere"))
        XCTAssertFalse(HardModePolicy.isConfirmationValid(""))
    }
}

final class SettingsStoreTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "FocusFeedTests.\(UUID().uuidString)")
    }

    func testDefaults() {
        let store = SettingsStore(defaults: defaults)
        let s = store.settings
        XCTAssertTrue(s.instagram.blockReels)
        XCTAssertTrue(s.instagram.blockExplore)
        XCTAssertTrue(s.instagram.blockSuggested)
        XCTAssertTrue(s.instagram.blockAds)
        XCTAssertFalse(s.instagram.blockStories, "Stories sind per Default sichtbar")
        XCTAssertTrue(s.instagram.feedLimitEnabled)
        XCTAssertEqual(s.instagram.mode, .normal)
        XCTAssertTrue(s.youtube.blockShorts)
        XCTAssertTrue(s.youtube.blockHomeFeed)
        XCTAssertTrue(s.youtube.blockRelated)
        XCTAssertTrue(s.youtube.blockAutoplay)
        XCTAssertFalse(s.youtube.blockComments, "Kommentare sind per Default sichtbar")
        XCTAssertFalse(s.general.hardMode)
    }

    func testPersistence() {
        let store = SettingsStore(defaults: defaults)
        store.request({ var s = store.settings; s.instagram.blockStories = true; s.general.setDailyLimit(45, for: .youtube); return s }())
        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertTrue(reloaded.settings.instagram.blockStories)
        XCTAssertEqual(reloaded.settings.general.dailyLimit(for: .youtube), 45)
    }

    func testHardModeGatesLoosening() {
        let store = SettingsStore(defaults: defaults)
        store.binding(\.general.hardMode).wrappedValue = true
        XCTAssertTrue(store.settings.general.hardMode, "Hard Mode einschalten geht sofort")

        store.binding(\.instagram.blockReels).wrappedValue = false
        XCTAssertTrue(store.settings.instagram.blockReels, "Lockern darf nicht sofort greifen")
        XCTAssertNotNil(store.pendingChange)

        store.confirmPendingChange()
        XCTAssertFalse(store.settings.instagram.blockReels)
        XCTAssertNil(store.pendingChange)
    }

    func testHardModeTighteningIsImmediate() {
        let store = SettingsStore(defaults: defaults)
        store.binding(\.general.hardMode).wrappedValue = true
        store.binding(\.instagram.blockStories).wrappedValue = true
        XCTAssertTrue(store.settings.instagram.blockStories)
        XCTAssertNil(store.pendingChange)
    }

    func testCancelKeepsSettings() {
        let store = SettingsStore(defaults: defaults)
        store.binding(\.general.hardMode).wrappedValue = true
        store.binding(\.general.hardMode).wrappedValue = false
        store.cancelPendingChange()
        XCTAssertTrue(store.settings.general.hardMode)
    }
}

final class FilterSettingsCodingTests: XCTestCase {
    func testRoundTrip() throws {
        var s = FilterSettings.default
        s.instagram.mode = .followingOnly
        s.youtube.blockComments = true
        s.general.setDailyLimit(0, for: .instagram)
        let data = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(FilterSettings.self, from: data), s)
    }

    func testMissingKeysFallBackToDefaults() throws {
        // Ältere/unvollständige Version der gespeicherten Einstellungen
        let json = #"{"instagram":{"blockReels":false},"general":{"hardMode":true}}"#
        let s = try JSONDecoder().decode(FilterSettings.self, from: Data(json.utf8))
        XCTAssertFalse(s.instagram.blockReels)
        XCTAssertTrue(s.instagram.blockAds)
        XCTAssertEqual(s.instagram.feedLimit, InstagramSettings().feedLimit)
        XCTAssertEqual(s.youtube, YouTubeSettings())
        XCTAssertTrue(s.general.hardMode)
        XCTAssertEqual(s.general.dailyLimit(for: .instagram), GeneralSettings.defaultDailyLimit)
    }

    func testUnknownEnumValueFallsBack() throws {
        let json = #"{"instagram":{"mode":"tiktokMode"}}"#
        let s = try JSONDecoder().decode(FilterSettings.self, from: Data(json.utf8))
        XCTAssertEqual(s.instagram.mode, .normal)
    }
}

final class WebConfigTests: XCTestCase {
    func testConfigContainsActiveRulesOnly() {
        var s = FilterSettings.default
        s.instagram.blockReels = false
        let config = WebFilterConfig(module: InstagramModule(), settings: s)
        XCTAssertFalse(config.urlRules.contains { $0.id == "reels" })
        XCTAssertEqual(config.enabled["reels"], false)
        XCTAssertEqual(config.enabled["appPromo"], true)
        XCTAssertEqual(config.feedLimit, s.instagram.feedLimit)
    }

    func testFeedLimitOffInMessagesMode() {
        var s = FilterSettings.default
        s.instagram.mode = .messagesOnly
        XCTAssertEqual(InstagramModule().feedLimit(settings: s), 0)
        XCTAssertEqual(InstagramModule().ruleStates(settings: s)["reels"], true)
    }

    func testJSONIsValid() throws {
        let config = WebFilterConfig(module: YouTubeModule(), settings: .default)
        let object = try JSONSerialization.jsonObject(with: Data(config.json.utf8)) as? [String: Any]
        XCTAssertEqual(object?["platform"] as? String, "youtube")
    }
}

/// Prüft, dass Swift-Regel-IDs und JS-Selektor-Dateien zusammenpassen.
final class SelectorFilesTests: XCTestCase {
    func testSelectorFilesAreBundledAndContainAllRuleIDs() {
        XCTAssertFalse(WebScripts.resource("focusfeed-core").isEmpty, "focusfeed-core.js fehlt im Bundle")
        for module in Platforms.all.values {
            let source = WebScripts.resource(module.selectorsResourceName)
            XCTAssertFalse(source.isEmpty, "\(module.selectorsResourceName).js fehlt im Bundle")
            for ruleID in module.ruleStates(settings: .default).keys {
                XCTAssertTrue(source.contains("id: '\(ruleID)'"), "Regel '\(ruleID)' fehlt in \(module.selectorsResourceName).js")
            }
        }
    }

    func testURLRulePatternsCompile() {
        for module in Platforms.all.values {
            for rule in module.urlRules {
                XCTAssertNoThrow(try NSRegularExpression(pattern: rule.pattern), rule.pattern)
            }
        }
    }
}
