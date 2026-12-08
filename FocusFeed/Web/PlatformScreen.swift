import SwiftUI
import UIKit

/// Eine Plattform im Vollbild: WebView ohne eigene Leisten, Statusleisten-Bereich in der Farbe
/// der Seite, Ladebildschirm bis zum ersten Inhalt, bei erreichtem Limit der Sperrbildschirm.
struct PlatformScreen: View {
    let platform: PlatformID

    @EnvironmentObject private var webStore: WebViewStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var usage: UsageTracker

    var body: some View {
        let controller = webStore.controller(for: platform)
        let locked = usage.isLocked(platform, settings: settings.settings)

        PlatformContent(controller: controller, locked: locked, platform: platform)
            .onAppear { controller.loadIfNeeded() }
            .onChange(of: locked, initial: true) { _, isLocked in
                if isLocked { controller.pauseMedia() }
            }
    }
}

/// Beobachtet den Controller (Seitenfarbe, Ladezustand) für die Vollbild-Darstellung.
private struct PlatformContent: View {
    @ObservedObject var controller: PlatformWebController
    let locked: Bool
    let platform: PlatformID

    var body: some View {
        ZStack {
            // Hinter Statusleiste und Home-Indikator: dieselbe Farbe wie die Seite.
            Color(uiColor: controller.pageColor)
                .ignoresSafeArea()

            PlatformWebView(controller: controller)
                .ignoresSafeArea(.container, edges: .bottom)
                .opacity(controller.hasContent ? 1 : 0)

            if !controller.hasContent {
                LaunchPlaceholder(platform: platform)
                    .transition(.opacity)
            }

            if locked {
                LockView(platform: platform)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.25), value: controller.hasContent)
        .animation(.easeOut(duration: 0.25), value: locked)
    }
}

/// Ladebildschirm beim ersten Start (statt weißer Website-Fläche).
private struct LaunchPlaceholder: View {
    let platform: PlatformID

    var body: some View {
        let module = Platforms.module(for: platform)
        VStack(spacing: 16) {
            Image(systemName: module.systemImage)
                .font(.system(size: 44, weight: .regular))
                .foregroundStyle(.secondary)
            ProgressView()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }
}

/// Kleiner schwebender Knopf am Bildschirmrand: Fortschrittsring + Minuten.
/// Tippen öffnet das Menü, Ziehen verschiebt ihn senkrecht (Position bleibt gespeichert).
struct FloatingTimerButton: View {
    let platform: PlatformID
    let onTap: () -> Void

    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var usage: UsageTracker

    /// Senkrechte Position als Anteil der verfügbaren Höhe (0 = oben, 1 = unten).
    @AppStorage("focusfeed.bubble.y") private var storedY: Double = 0.62
    /// Rechts (true) oder links angedockt.
    @AppStorage("focusfeed.bubble.trailing") private var trailing = true
    @State private var dragOffset: CGSize = .zero
    @State private var isDragging = false

    private let size: CGFloat = 44

    var body: some View {
        GeometryReader { proxy in
            let limit = settings.settings.general.dailyLimit(for: platform)
            let today = usage.secondsToday(platform)
            let fraction = limit > 0 ? min(1, today / Double(limit * 60)) : 0
            let warn = limit > 0 && fraction >= 0.8
            let minutes = limit > 0 ? max(0, limit - Int(today / 60)) : Int(today / 60)

            let usableHeight = max(1, proxy.size.height - size)
            let baseY = CGFloat(storedY) * usableHeight + size / 2
            let baseX = trailing ? proxy.size.width - size / 2 - 6 : size / 2 + 6

            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                Circle()
                    .stroke(Color.primary.opacity(0.12), lineWidth: 3)
                    .padding(3)
                if limit > 0 {
                    Circle()
                        .trim(from: 0, to: fraction)
                        .stroke(warn ? Color.orange : Color.accentColor,
                                style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(3)
                }
                Text("\(minutes)")
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(warn ? Color.orange : Color.primary)
            }
            .frame(width: size, height: size)
            .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
            .opacity(isDragging ? 1 : 0.85)
            .scaleEffect(isDragging ? 1.1 : 1)
            .contentShape(Circle())
            .position(x: baseX + dragOffset.width, y: baseY + dragOffset.height)
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        isDragging = true
                        dragOffset = value.translation
                    }
                    .onEnded { value in
                        let finalX = baseX + value.translation.width
                        let finalY = baseY + value.translation.height
                        withAnimation(.spring(duration: 0.35, bounce: 0.25)) {
                            trailing = finalX > proxy.size.width / 2
                            storedY = Double(min(max(0, (finalY - size / 2) / usableHeight), 1))
                            dragOffset = .zero
                            isDragging = false
                        }
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
            )
            .simultaneousGesture(TapGesture().onEnded {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onTap()
            })
            .accessibilityElement()
            .accessibilityLabel(limit > 0 ? "Noch \(minutes) Minuten. Menü öffnen" : "\(minutes) Minuten heute. Menü öffnen")
            .accessibilityAddTraits(.isButton)
        }
    }
}

/// Menü als halbes Sheet: Zeit heute, Plattform wechseln, Startseite, Statistik, Einstellungen.
struct ControlSheet: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var usage: UsageTracker
    @EnvironmentObject private var webStore: WebViewStore

    var body: some View {
        let platform = appState.currentPlatform
        let limit = settings.settings.general.dailyLimit(for: platform)
        let today = usage.secondsToday(platform)
        let fraction = limit > 0 ? min(1, today / Double(limit * 60)) : 0
        let warn = limit > 0 && fraction >= 0.8

        VStack(alignment: .leading, spacing: 20) {
            // Zeit
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(limit > 0 ? "\(Int(today / 60)) von \(limit) Min" : DurationFormat.minutes(today))
                        .font(.title2.bold())
                        .monospacedDigit()
                        .foregroundStyle(warn ? Color.orange : Color.primary)
                    Text("heute")
                        .foregroundStyle(.secondary)
                    Spacer()
                    if settings.settings.general.hardMode {
                        Label("Hard Mode", systemImage: "lock.fill")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                if limit > 0 {
                    ProgressView(value: fraction)
                        .tint(warn ? .orange : .accentColor)
                }
                Label("Diese Session: \(DurationFormat.clock(usage.activePlatform == platform ? usage.sessionSeconds() : 0))",
                      systemImage: "timer")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            // Plattform wechseln
            HStack(spacing: 10) {
                ForEach(PlatformID.allCases) { id in
                    let module = Platforms.module(for: id)
                    Button {
                        appState.selectedTab = .platform(id)
                    } label: {
                        Label(module.displayName, systemImage: module.systemImage)
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.plain)
                    .background(id == platform ? Color.accentColor.opacity(0.18) : Color(uiColor: .secondarySystemBackground),
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .foregroundStyle(id == platform ? Color.accentColor : Color.primary)
                }
            }

            // Aktionen
            HStack(spacing: 10) {
                SheetAction(title: "Start", systemImage: "house") {
                    webStore.controller(for: platform).loadStartPage()
                    appState.sheet = nil
                }
                SheetAction(title: "Neu laden", systemImage: "arrow.clockwise") {
                    webStore.controller(for: platform).reload()
                    appState.sheet = nil
                }
                SheetAction(title: "Statistik", systemImage: "chart.bar") {
                    appState.sheet = .stats
                }
                SheetAction(title: "Einstellungen", systemImage: "gearshape") {
                    appState.sheet = .settings
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

private struct SheetAction: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.title3)
                Text(title)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(Color(uiColor: .secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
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
