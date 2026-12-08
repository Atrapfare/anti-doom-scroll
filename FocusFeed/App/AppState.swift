import SwiftUI

/// Tabs der App. Plattformen laufen im Vollbild; Statistik und Einstellungen öffnen als Sheet.
enum AppTab: Hashable {
    case platform(PlatformID)
    case stats
    case settings
}

/// Native Sheets über der Vollbild-WebView.
enum AppSheet: String, Identifiable {
    case menu
    case stats
    case settings
    var id: String { rawValue }
}

/// Ein Pfad, der nach einem focusfeed://-Link in einer Plattform geöffnet werden soll.
struct PendingPath: Equatable {
    let platform: PlatformID
    let path: String
    let id = UUID()
}

/// Globaler UI-Zustand: sichtbare Plattform, Sheets, Toast-Meldungen, Deep Links.
final class AppState: ObservableObject {
    /// Die Plattform, die im Vollbild sichtbar ist.
    @Published var currentPlatform: PlatformID = .instagram
    /// Offenes Sheet (Menü, Statistik, Einstellungen) oder nil.
    @Published var sheet: AppSheet?
    @Published private(set) var toast: String?
    @Published var pendingPath: PendingPath?

    private var toastID = UUID()

    /// Kompatibilität: „Tab“ = Plattform, oder das offene Statistik-/Einstellungs-Sheet.
    var selectedTab: AppTab {
        get {
            switch sheet {
            case .stats: return .stats
            case .settings: return .settings
            case .menu, .none: return .platform(currentPlatform)
            }
        }
        set {
            switch newValue {
            case .platform(let platform):
                currentPlatform = platform
                sheet = nil
            case .stats:
                sheet = .stats
            case .settings:
                sheet = .settings
            }
        }
    }

    /// Kurze native Meldung, z. B. „Blockiert: Reels“.
    func showToast(_ message: String) {
        let id = UUID()
        toastID = id
        toast = message
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2.2))
            guard let self, self.toastID == id else { return }
            self.toast = nil
        }
    }

    /// Verarbeitet focusfeed://-Links (z. B. aus der Kurzbefehle-Automation).
    func handle(url: URL) {
        guard let link = DeepLink.parse(url) else { return }
        switch link {
        case .settings:
            selectedTab = .settings
        case .stats:
            selectedTab = .stats
        case .platform(let platform, let path):
            selectedTab = .platform(platform)
            if let path {
                pendingPath = PendingPath(platform: platform, path: path)
            }
        }
    }
}
