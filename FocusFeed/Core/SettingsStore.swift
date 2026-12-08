import Foundation
import SwiftUI

/// Eine Lockerung, die im Hard Mode erst bestätigt werden muss.
struct PendingChange: Identifiable {
    let id = UUID()
    let candidate: FilterSettings
    let reasons: [String]
}

/// Hält die Einstellungen, speichert sie in UserDefaults und setzt den Hard Mode durch.
///
/// Views ändern Einstellungen ausschließlich über `binding(_:)` oder `request(_:)`.
/// Lockernde Änderungen im Hard Mode landen in `pendingChange` und werden erst nach
/// erfolgreichem Gate (`HardModeGateView`) übernommen.
///
/// Bewusst nicht `@MainActor`: Die Klasse fasst kein UIKit/WebKit an und wird nur vom
/// Main Thread (SwiftUI) benutzt.
final class SettingsStore: ObservableObject {
    static let storageKey = "focusfeed.settings.v1"

    @Published private(set) var settings: FilterSettings
    @Published var pendingChange: PendingChange?

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(FilterSettings.self, from: data) {
            settings = decoded
        } else {
            settings = .default
        }
    }

    /// Binding auf eine einzelne Einstellung, das den Hard Mode respektiert.
    func binding<Value>(_ keyPath: WritableKeyPath<FilterSettings, Value>) -> Binding<Value> {
        Binding(
            get: { self.settings[keyPath: keyPath] },
            set: { newValue in
                var candidate = self.settings
                candidate[keyPath: keyPath] = newValue
                self.request(candidate)
            }
        )
    }

    /// Binding auf das Tageslimit einer Plattform.
    func dailyLimitBinding(for platform: PlatformID) -> Binding<Int> {
        Binding(
            get: { self.settings.general.dailyLimit(for: platform) },
            set: { newValue in
                var candidate = self.settings
                candidate.general.setDailyLimit(newValue, for: platform)
                self.request(candidate)
            }
        )
    }

    /// Übernimmt `candidate` sofort, oder – im Hard Mode bei Lockerung – erst nach dem Gate.
    func request(_ candidate: FilterSettings) {
        guard candidate != settings else { return }
        if HardModePolicy.requiresGate(from: settings, to: candidate) {
            pendingChange = PendingChange(
                candidate: candidate,
                reasons: HardModePolicy.looseningChanges(from: settings, to: candidate)
            )
        } else {
            commit(candidate)
        }
    }

    /// Wird vom Gate nach Wartezeit + Satz aufgerufen.
    func confirmPendingChange() {
        guard let change = pendingChange else { return }
        pendingChange = nil
        commit(change.candidate)
    }

    func cancelPendingChange() {
        pendingChange = nil
    }

    private func commit(_ newSettings: FilterSettings) {
        settings = newSettings
        if let data = try? JSONEncoder().encode(newSettings) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
