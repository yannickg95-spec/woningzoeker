import SwiftUI

struct InstellingenView: View {
    @Environment(Meldingen.self) private var meldingen
    @Environment(\.openURL) private var openURL
    @State private var gekopieerd = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    switch meldingen.stand {
                    case .onbekend:
                        ProgressView()
                    case .nietGevraagd:
                        Button("Meldingen aanzetten") { Task { await meldingen.vraagToestemming() } }
                    case .uit:
                        Text("Meldingen staan uit.")
                        Button("Open Instellingen") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                    case .aan:
                        Label("Meldingen staan aan", systemImage: "checkmark.circle.fill")
                    }
                } footer: {
                    Text("Je krijgt een melding na elke update. Zijn er geen nieuwe woningen, dan komt hij zonder geluid binnen.")
                }

                if meldingen.stand == .aan {
                    Section("Toestelcode") {
                        if let code = meldingen.toestelcode {
                            Text(code).font(.footnote.monospaced()).textSelection(.enabled)
                            Button(gekopieerd ? "Gekopieerd" : "Kopieer de toestelcode") {
                                UIPasteboard.general.string = code
                                gekopieerd = true
                            }
                            Text("Zet deze code in GitHub bij het geheim DEVICE_TOKENS. Heb je twee toestellen, zet er dan een komma tussen.")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else if let fout = meldingen.fout {
                            Text("Geen toestelcode gekregen: \(fout)").foregroundStyle(.red)
                        } else {
                            ProgressView()
                        }
                    }
                }

                Section {
                    Link("Open de website", destination: URL(string: "https://yannickg95-spec.github.io/woningzoeker/")!)
                }
            }
            .navigationTitle("Meldingen")
        }
    }
}
