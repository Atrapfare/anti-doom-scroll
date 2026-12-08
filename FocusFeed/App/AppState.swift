import SwiftUI

/// Tabs der App.
enum AppTab: Hashable {
    case platform(PlatformID)
    case stats
    case settings
}

/// Ein Pfad, der nach einem focusfeed://-Link in einer Plattform geöffnet werden soll.
struct PendingPath: Equatable {
    let platform: PlatformID
    let path: String
    let id = UUID()
}

/// Globaler UI-Zustand: ausgewählter Tab, Toast-Meldungen, Deep Links.
final class AppState: ObservableObject {
    @Published var selectedTab: AppTab = .platform(.instagram)
    @Published private(set) var toast: String?
    @Published var pendingPath: PendingPath?

    private var toastID = UUID()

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
