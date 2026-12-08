import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var settings: SettingsStore

    /// Auswahl für Tageslimits (Minuten, 0 = aus).
    static let dailyLimitOptions = [0, 5, 10, 15, 20, 30, 45, 60, 90, 120, 180]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        InstagramSettingsView()
                    } label: {
                        Label("Instagram", systemImage: "camera")
                    }
                    NavigationLink {
                        YouTubeSettingsView()
                    } label: {
                        Label("YouTube", systemImage: "play.rectangle")
                    }
                } header: {
                    Text("Filter")
                }

                Section {
                    ForEach(PlatformID.allCases) { platform in
                        Picker(Platforms.module(for: platform).displayName, selection: settings.dailyLimitBinding(for: platform)) {
                            ForEach(Self.dailyLimitOptions, id: \.self) { minutes in
                                Text(minutes == 0 ? "Kein Limit" : "\(minutes) Min").tag(minutes)
                            }
                        }
                    }
                } header: {
                    Text("Tageslimit")
                } footer: {
                    Text("Nach Ablauf des Limits erscheint ein Sperrbildschirm bis Mitternacht. Die Zeit läuft nur, solange der Tab sichtbar ist.")
                }

                Section {
                    Toggle(isOn: settings.binding(\.general.hardMode)) {
                        Label("Hard Mode", systemImage: "lock.shield")
                    }
                } header: {
                    Text("Schutz vor Impuls-Änderungen")
                } footer: {
                    Text("Im Hard Mode musst du beim Lockern einer Einstellung \(HardModePolicy.waitSeconds) Sekunden warten und einen Satz abtippen. Verschärfen geht immer sofort.")
                }

                Section {
                    NavigationLink {
                        DebugView()
                    } label: {
                        Label("Debug", systemImage: "ladybug")
                    }
                }

                Section {
                    ShortcutRow(url: "focusfeed://instagram", description: "Instagram-Tab öffnen")
                    ShortcutRow(url: "focusfeed://youtube", description: "YouTube-Tab öffnen")
                    ShortcutRow(url: "focusfeed://instagram/direct/inbox/", description: "Direkt in die DMs")
                } header: {
                    Text("Kurzbefehle")
                } footer: {
                    Text("Kurzbefehle-App → Automation → „App“ → Instagram „Wird geöffnet“ → Aktion „URL öffnen“ mit focusfeed://instagram. Details in der README.")
                }

                Section {
                    LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–")
                    Text("Alle Daten (Einstellungen, Statistik) bleiben lokal auf diesem Gerät. FocusFeed sendet nichts außer den normalen Anfragen an Instagram und YouTube.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Über FocusFeed")
                }
            }
            .navigationTitle("Einstellungen")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}

private struct ShortcutRow: View {
    let url: String
    let description: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(description)
                Text(url).font(.caption.monospaced()).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                UIPasteboard.general.string = url
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Kopieren")
        }
    }
}

/// Kleiner Hinweis neben Schaltern, wenn der Hard Mode aktiv ist.
struct HardModeFooter: View {
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        if settings.settings.general.hardMode {
            Label("Hard Mode aktiv: Lockern dauert \(HardModePolicy.waitSeconds) Sekunden.", systemImage: "lock.fill")
        }
    }
}
