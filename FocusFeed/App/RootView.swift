import SwiftUI

/// Tab-Bar: eine WebView pro Plattform + Statistik + Einstellungen.
struct RootView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var usage: UsageTracker
    @EnvironmentObject private var webStore: WebViewStore
    @Environment(\.scenePhase) private var scenePhase

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            ForEach(PlatformID.allCases) { platform in
                let module = Platforms.module(for: platform)
                PlatformScreen(platform: platform)
                    .tabItem { Label(module.displayName, systemImage: module.systemImage) }
                    .tag(AppTab.platform(platform))
            }

            StatsView()
                .tabItem { Label("Statistik", systemImage: "chart.bar") }
                .tag(AppTab.stats)

            SettingsView()
                .tabItem { Label("Einstellungen", systemImage: "gearshape") }
                .tag(AppTab.settings)
        }
        .overlay(alignment: .top) {
            ToastView(message: appState.toast)
                .animation(.spring(duration: 0.3), value: appState.toast)
        }
        .sheet(item: $settings.pendingChange) { change in
            HardModeGateView(change: change)
        }
        // Einstellungen live in alle WebViews übertragen (ohne Reload).
        .onReceive(settings.$settings) { newSettings in
            webStore.apply(settings: newSettings)
        }
        // Deep Link mit Pfad (focusfeed://instagram/direct/inbox/)
        .onChange(of: appState.pendingPath) { _, pending in
            guard let pending else { return }
            webStore.controller(for: pending.platform).open(path: pending.path)
            appState.pendingPath = nil
        }
        // Nutzungszeit messen
        .onReceive(ticker) { now in
            usage.tick(now: now)
        }
        .onChange(of: appState.selectedTab, initial: true) { _, _ in updateActivePlatform() }
        .onChange(of: scenePhase) { _, _ in updateActivePlatform() }
    }

    private func updateActivePlatform() {
        guard scenePhase == .active, case .platform(let platform) = appState.selectedTab else {
            usage.setActive(nil)
            return
        }
        usage.setActive(platform)
    }
}

/// Kleine native Meldung oben, z. B. „Blockiert: Reels“.
struct ToastView: View {
    let message: String?

    var body: some View {
        if let message {
            Label(message, systemImage: "hand.raised.fill")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.thinMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .allowsHitTesting(false)
        }
    }
}
