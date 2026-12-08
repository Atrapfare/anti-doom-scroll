import SwiftUI

/// Debug-Bereich: Treffer pro Regel, Hervorheben statt Ausblenden, Logs.
/// Hilft, kaputte Selektoren nach DOM-Änderungen schnell zu finden.
struct DebugView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var debug: DebugStore
    @EnvironmentObject private var webStore: WebViewStore

    var body: some View {
        Form {
            Section {
                Toggle("Hervorheben statt Ausblenden", isOn: settings.binding(\.general.debugHighlight))
            } footer: {
                Text("Gefilterte Elemente werden rot umrandet statt ausgeblendet. So siehst du, ob eine Regel das Richtige trifft. Steht eine Regel auf 0, obwohl der Inhalt sichtbar ist, ist der Selektor veraltet.")
            }

            ForEach(PlatformID.allCases) { platform in
                Section {
                    if let url = debug.currentURL[platform] {
                        Text(url)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    let rules = debug.ruleCounts[platform] ?? []
                    if rules.isEmpty {
                        Text("Noch keine Daten – öffne den Tab.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(rules) { rule in
                        HStack {
                            Text(rule.label)
                                .foregroundStyle(rule.enabled ? Color.primary : Color.secondary)
                            Text(rule.id)
                                .font(.caption.monospaced())
                                .foregroundStyle(.tertiary)
                            Spacer()
                            Text(rule.enabled ? "\(rule.count)" : "aus")
                                .monospacedDigit()
                                .foregroundStyle(rule.enabled ? (rule.count > 0 ? Color.green : Color.orange) : Color.secondary)
                        }
                    }
                    let blocks = debug.blockCounts[platform] ?? [:]
                    ForEach(blocks.keys.sorted(), id: \.self) { label in
                        LabeledContent("Navigation blockiert: \(label)", value: "\(blocks[label] ?? 0)×")
                    }
                    Button("Seite neu laden") { webStore.controller(for: platform).reload() }
                } header: {
                    Text(Platforms.module(for: platform).displayName)
                }
            }

            Section {
                Text("Safari Web Inspector: Auf dem iPhone Einstellungen → Apps → Safari → Erweitert → „Web-Inspektor“ einschalten. Dann iPhone per Kabel an den Mac, Safari auf dem Mac → Menü „Entwickler“ → dein iPhone → FocusFeed → Seite auswählen.")
                    .font(.footnote)
            } header: {
                Text("Web Inspector")
            }

            Section {
                if debug.logs.isEmpty {
                    Text("Keine Einträge").foregroundStyle(.secondary)
                }
                ForEach(debug.logs) { entry in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(entry.date.formatted(date: .omitted, time: .standard)) · \(Platforms.module(for: entry.platform).displayName)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Text(entry.message)
                            .font(.caption.monospaced())
                    }
                }
                if !debug.logs.isEmpty {
                    Button("Log leeren", role: .destructive) { debug.clearLogs() }
                }
            } header: {
                Text("Log")
            }
        }
        .navigationTitle("Debug")
    }
}
