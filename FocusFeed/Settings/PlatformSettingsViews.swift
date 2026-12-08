import SwiftUI

struct InstagramSettingsView: View {
    @EnvironmentObject private var settings: SettingsStore

    static let feedLimitOptions = [5, 10, 15, 20, 30, 40, 50, 75, 100]

    var body: some View {
        Form {
            Section {
                Picker("Modus", selection: settings.binding(\.instagram.mode)) {
                    ForEach(InstagramMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Modus")
            } footer: {
                Text(modeDescription)
            }

            Section {
                Toggle("Reels", isOn: settings.binding(\.instagram.blockReels))
                Toggle("Explore-Seite & -Grid", isOn: settings.binding(\.instagram.blockExplore))
                Toggle("Vorgeschlagene Posts & Accounts", isOn: settings.binding(\.instagram.blockSuggested))
                Toggle("Werbung / Sponsored", isOn: settings.binding(\.instagram.blockAds))
                Toggle("Stories", isOn: settings.binding(\.instagram.blockStories))
            } header: {
                Text("Blockieren")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Reels: Tab, /reels/-Seiten und Videos im Feed. Einzelne Reels, die dir jemand schickt, lassen sich weiterhin öffnen. Explore: Die Account-Suche bleibt nutzbar.")
                    HardModeFooter()
                }
            }

            Section {
                Toggle("Feed-Limit", isOn: settings.binding(\.instagram.feedLimitEnabled))
                if settings.settings.instagram.feedLimitEnabled {
                    Picker("Beiträge", selection: settings.binding(\.instagram.feedLimit)) {
                        ForEach(Self.feedLimitOptions, id: \.self) { count in
                            Text("\(count)").tag(count)
                        }
                    }
                }
            } header: {
                Text("Feed")
            } footer: {
                Text("Nach dieser Anzahl Beiträge im Home-Feed erscheint „Du bist durch“ und es geht nicht weiter. Neu laden zählt neu.")
            }
        }
        .navigationTitle("Instagram")
    }

    private var modeDescription: String {
        switch settings.settings.instagram.mode {
        case .normal: return "Normaler Feed, mit allen aktivierten Filtern."
        case .followingOnly: return "Nur Beiträge von Accounts, denen du folgst, chronologisch."
        case .messagesOnly: return "Startet direkt in den Nachrichten. Feed, Reels und Explore sind komplett weg."
        }
    }
}

struct YouTubeSettingsView: View {
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        Form {
            Section {
                Toggle("Shorts", isOn: settings.binding(\.youtube.blockShorts))
                Toggle("Startseiten-Empfehlungen", isOn: settings.binding(\.youtube.blockHomeFeed))
                Toggle("„Als Nächstes“ & Endscreen", isOn: settings.binding(\.youtube.blockRelated))
                Toggle("Autoplay des nächsten Videos", isOn: settings.binding(\.youtube.blockAutoplay))
                Toggle("Kommentare", isOn: settings.binding(\.youtube.blockComments))
            } header: {
                Text("Blockieren")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Mit blockierten Empfehlungen startet YouTube in deinen Abos. Die Suche erreichst du über die Lupe oben.")
                    HardModeFooter()
                }
            }
        }
        .navigationTitle("YouTube")
    }
}
