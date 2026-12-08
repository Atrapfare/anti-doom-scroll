import SwiftUI
import UIKit

/// Vollbild-Plattform (eine WebView pro Plattform, ohne Leisten) + schwebender Timer-Knopf.
/// Menü, Statistik und Einstellungen öffnen als native Sheets.
struct RootView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var usage: UsageTracker
    @EnvironmentObject private var webStore: WebViewStore
    @Environment(\.scenePhase) private var scenePhase

    /// Plattformen, die schon einmal angezeigt wurden (deren WebView bleibt im Speicher).
    @State private var visited: Set<PlatformID> = []

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            ForEach(PlatformID.allCases) { platform in
                if visited.contains(platform) || platform == appState.currentPlatform {
                    let isCurrent = platform == appState.currentPlatform
                    PlatformScreen(platform: platform)
                        .opacity(isCurrent ? 1 : 0)
                        .allowsHitTesting(isCurrent)
                        .accessibilityHidden(!isCurrent)
                        .zIndex(isCurrent ? 1 : 0)
                }
            }

            FloatingTimerButton(platform: appState.currentPlatform) {
                appState.sheet = .menu
            }
            .zIndex(2)
        }
        .overlay(alignment: .top) {
            ToastView(message: appState.toast)
                .animation(.spring(duration: 0.3), value: appState.toast)
        }
        .sheet(item: $appState.sheet) { sheet in
            Group {
                switch sheet {
                case .menu:
                    ControlSheet()
                        .presentationDetents([.height(300)])
                        .presentationDragIndicator(.visible)
                        .presentationCornerRadius(28)
                case .stats:
                    StatsView()
                        .presentationDragIndicator(.visible)
                case .settings:
                    SettingsView()
                        .presentationDragIndicator(.visible)
                }
            }
            // Hard-Mode-Abfrage muss über dem offenen Sheet erscheinen.
            .sheet(item: $settings.pendingChange) { change in
                HardModeGateView(change: change)
            }
            .environmentObject(appState)
            .environmentObject(settings)
            .environmentObject(usage)
            .environmentObject(webStore)
        }
        // Ohne offenes Sheet (z. B. vom Sperrbildschirm aus) direkt hier.
        .sheet(item: appState.sheet == nil ? $settings.pendingChange : .constant(nil)) { change in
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
        .onChange(of: appState.currentPlatform, initial: true) { _, platform in
            visited.insert(platform)
            updateActivePlatform()
        }
        .onChange(of: appState.sheet) { _, _ in updateActivePlatform() }
        #if DEBUG
        // Nur für Simulator-Screenshots: FF_PLATFORM=youtube, FF_SHEET=menu|stats|settings
        .task {
            let env = ProcessInfo.processInfo.environment
            if let id = env["FF_PLATFORM"].flatMap(PlatformID.init(rawValue:)) { appState.currentPlatform = id }
            if let sheet = env["FF_SHEET"].flatMap(AppSheet.init(rawValue:)) {
                try? await Task.sleep(for: .seconds(4))
                appState.sheet = sheet
            }
        }
        #endif
        .onChange(of: scenePhase) { _, _ in updateActivePlatform() }
        .onChange(of: appState.toast) { _, toast in
            if toast != nil { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
        }
    }

    private func updateActivePlatform() {
        // Zeit läuft, solange die Plattform sichtbar ist (das kleine Menü-Sheet zählt mit).
        let platformVisible = appState.sheet == nil || appState.sheet == .menu
        guard scenePhase == .active, platformVisible else {
            usage.setActive(nil)
            return
        }
        usage.setActive(appState.currentPlatform)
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
