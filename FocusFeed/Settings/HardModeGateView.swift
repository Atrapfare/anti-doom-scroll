import SwiftUI

/// Gate für lockernde Änderungen im Hard Mode: 60 Sekunden warten, dann einen Satz abtippen.
struct HardModeGateView: View {
    let change: PendingChange

    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.scenePhase) private var scenePhase

    @State private var start = Date()
    @State private var typed = ""
    @State private var pasteWarning = false

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = max(0, HardModePolicy.waitSeconds - Int(context.date.timeIntervalSince(start)))

                Form {
                    Section {
                        ForEach(change.reasons, id: \.self) { reason in
                            Label(reason, systemImage: "exclamationmark.triangle")
                        }
                    } header: {
                        Text("Du willst lockern")
                    } footer: {
                        Text("Hard Mode ist aktiv. Nimm dir einen Moment: Brauchst du das gerade wirklich?")
                    }

                    if remaining > 0 {
                        Section {
                            HStack {
                                Spacer()
                                VStack(spacing: 8) {
                                    Text("\(remaining)")
                                        .font(.system(size: 64, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .contentTransition(.numericText())
                                    Text("Sekunden warten")
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .padding(.vertical, 12)
                        } footer: {
                            Text("Wenn du die App verlässt, beginnt die Wartezeit von vorn.")
                        }
                    } else {
                        Section {
                            Text(HardModePolicy.confirmationSentence)
                                .font(.callout.italic())
                            TextField("Satz abtippen", text: $typed, axis: .vertical)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } header: {
                            Text("Tippe diesen Satz ab")
                        } footer: {
                            if pasteWarning {
                                Text("Bitte abtippen, nicht einfügen.")
                                    .foregroundStyle(.red)
                            }
                        }

                        Section {
                            Button("Lockern bestätigen", role: .destructive) {
                                settings.confirmPendingChange()
                            }
                            .disabled(!HardModePolicy.isConfirmationValid(typed))
                        }
                    }
                }
            }
            .navigationTitle("Hard Mode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { settings.cancelPendingChange() }
                }
            }
        }
        .interactiveDismissDisabled(false)
        // Einfügen verhindern: Mehr als 2 Zeichen auf einmal = Einfügen/Vorschlag → zurücksetzen.
        .onChange(of: typed) { oldValue, newValue in
            if newValue.count - oldValue.count > 2 {
                typed = ""
                pasteWarning = true
            }
        }
        // App verlassen → Wartezeit startet neu.
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                start = Date()
                typed = ""
            }
        }
    }
}
