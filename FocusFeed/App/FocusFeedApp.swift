import SwiftUI

@main
struct FocusFeedApp: App {
    @StateObject private var appState: AppState
    @StateObject private var settings: SettingsStore
    @StateObject private var debug: DebugStore
    @StateObject private var usage: UsageTracker
    @StateObject private var webStore: WebViewStore

    init() {
        let appState = AppState()
        let settings = SettingsStore()
        let debug = DebugStore()
        _appState = StateObject(wrappedValue: appState)
        _settings = StateObject(wrappedValue: settings)
        _debug = StateObject(wrappedValue: debug)
        _usage = StateObject(wrappedValue: UsageTracker())
        _webStore = StateObject(wrappedValue: WebViewStore(settings: settings.settings, appState: appState, debug: debug))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environmentObject(settings)
                .environmentObject(debug)
                .environmentObject(usage)
                .environmentObject(webStore)
                // focusfeed://instagram, focusfeed://youtube, focusfeed://settings …
                .onOpenURL { url in appState.handle(url: url) }
        }
    }
}
