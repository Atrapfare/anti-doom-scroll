import SwiftUI

/// Ein Plattform-Tab: Leiste mit Session-Timer + WebView, bei erreichtem Limit der Sperrbildschirm.
struct PlatformScreen: View {
    let platform: PlatformID

    @EnvironmentObject private var webStore: WebViewStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var usage: UsageTracker

    var body: some View {
        let controller = webStore.controller(for: platform)
        let locked = usage.isLocked(platform, settings: settings.settings)

        VStack(spacing: 0) {
            PlatformToolbar(platform: platform, controller: controller)
            ZStack {
                PlatformWebView(controller: controller)
                if locked {
                    LockView(platform: platform)
                        .transition(.opacity)
                }
            }
        }
        .onAppear { controller.loadIfNeeded() }
        .onChange(of: locked, initial: true) { _, isLocked in
            if isLocked { controller.pauseMedia() }
        }
    }
}

/// Schmale Leiste über der WebView: Zurück, Start, Session-Timer, Tageszeit/Limit.
struct PlatformToolbar: View {
    let platform: PlatformID
    @ObservedObject var controller: PlatformWebController

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var usage: UsageTracker

    var body: some View {
        let limit = settings.settings.general.dailyLimit(for: platform)
        let today = usage.secondsToday(platform)

        HStack(spacing: 14) {
            Button { controller.goBack() } label: {
                Image(systemName: "chevron.backward")
            }
            .disabled(!controller.canGoBack)
            .accessibilityLabel("Zurück")

            Button { controller.loadStartPage() } label: {
                Image(systemName: "house")
            }
            .accessibilityLabel("Startseite")

            Spacer(minLength: 0)

            if controller.isLoading {
                ProgressView().controlSize(.small)
            }

            Label(DurationFormat.clock(usage.activePlatform == platform ? usage.sessionSeconds() : 0), systemImage: "timer")
                .monospacedDigit()
                .accessibilityLabel("Session-Dauer")

            if limit > 0 {
                Text("\(Int(today / 60))/\(limit) Min")
                    .monospacedDigit()
                    .foregroundStyle(today >= Double(limit * 60) * 0.8 ? Color.orange : Color.secondary)
            } else {
                Text(DurationFormat.minutes(today))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            if settings.settings.general.hardMode {
                Image(systemName: "lock.fill")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Hard Mode aktiv")
            }
        }
        .font(.footnote)
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(.bar)
        .overlay(alignment: .bottom) {
            if limit > 0 {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(today >= Double(limit * 60) * 0.8 ? Color.orange : Color.accentColor)
                        .frame(width: proxy.size.width * min(1, today / Double(limit * 60)), height: 2)
                }
                .frame(height: 2)
            }
        }
    }
}

/// Sperrbildschirm, wenn das Tageslimit erreicht ist.
struct LockView: View {
    let platform: PlatformID

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var usage: UsageTracker

    var body: some View {
        let module = Platforms.module(for: platform)
        let limit = settings.settings.general.dailyLimit(for: platform)

        VStack(spacing: 18) {
            Image(systemName: "hourglass.bottomhalf.filled")
                .font(.system(size: 56))
                .foregroundStyle(.orange)
            Text("Tageslimit erreicht")
                .font(.title.bold())
            Text("Du warst heute \(DurationFormat.minutes(usage.secondsToday(platform))) auf \(module.displayName). Dein Limit sind \(limit) Minuten.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Text("Morgen geht's weiter. Zeit für etwas anderes.")
                .font(.headline)

            if !settings.settings.general.hardMode {
                Button("Limit in den Einstellungen ändern") {
                    appState.selectedTab = .settings
                }
                .buttonStyle(.bordered)
                .padding(.top, 8)
            } else {
                Label("Hard Mode ist aktiv", systemImage: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
    }
}
