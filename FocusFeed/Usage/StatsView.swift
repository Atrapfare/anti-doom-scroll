import Charts
import SwiftUI

/// Lokale Nutzungsstatistik: heute, letzte 7 Tage, Durchschnitt.
struct StatsView: View {
    @EnvironmentObject private var usage: UsageTracker
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var settings: SettingsStore

    private struct Bar: Identifiable {
        let id = UUID()
        let day: Date
        let platform: String
        let minutes: Double
    }

    var body: some View {
        let week = usage.log.lastDays(7)
        let bars = week.flatMap { entry in
            PlatformID.allCases.map { platform in
                Bar(day: entry.date,
                    platform: Platforms.module(for: platform).displayName,
                    minutes: (entry.seconds[platform] ?? 0) / 60)
            }
        }

        NavigationStack {
            List {
                Section {
                    ForEach(PlatformID.allCases) { platform in
                        let seconds = usage.secondsToday(platform)
                        let limit = settings.settings.general.dailyLimit(for: platform)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Label(Platforms.module(for: platform).displayName,
                                      systemImage: Platforms.module(for: platform).systemImage)
                                Spacer()
                                Text(DurationFormat.minutes(seconds))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            if limit > 0 {
                                ProgressView(value: min(1, seconds / Double(limit * 60))) {
                                    Text("Limit: \(limit) Min")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .tint(seconds >= Double(limit * 60) ? .red : .accentColor)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("Heute")
                }

                Section {
                    Chart(bars) { bar in
                        BarMark(
                            x: .value("Tag", bar.day, unit: .day),
                            y: .value("Minuten", bar.minutes)
                        )
                        .foregroundStyle(by: .value("Plattform", bar.platform))
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day)) { _ in
                            AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                        }
                    }
                    .chartYAxisLabel("Min")
                    .frame(height: 220)
                    .padding(.vertical, 8)
                } header: {
                    Text("Letzte 7 Tage")
                }

                Section {
                    ForEach(PlatformID.allCases) { platform in
                        let total = week.reduce(0) { $0 + ($1.seconds[platform] ?? 0) }
                        LabeledContent(Platforms.module(for: platform).displayName) {
                            Text("Ø \(DurationFormat.minutes(total / 7)) pro Tag · \(DurationFormat.minutes(total)) gesamt")
                                .monospacedDigit()
                        }
                    }
                } header: {
                    Text("Durchschnitt (7 Tage)")
                } footer: {
                    Text("Die Statistik wird nur lokal gespeichert (90 Tage) und nie übertragen.")
                }
            }
            .navigationTitle("Statistik")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}
