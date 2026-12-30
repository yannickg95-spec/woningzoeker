import SwiftUI

struct InstellingenView: View {
    @Environment(Meldingen.self) private var meldingen
    @Environment(Winkel.self) private var winkel
    @Environment(\.openURL) private var openURL
    @State private var gekopieerd = false

    @FocusState private var typt: Bool

    var body: some View {
        @Bindable var winkel = winkel
        NavigationStack {
            Form {
                Section {
                    bedrag("Hoogste inkomen", $winkel.inkomen.eerste)
                    bedrag("Tweede inkomen", $winkel.inkomen.tweede)
                    bedrag("Spaargeld samen", $winkel.inkomen.spaargeld)
                } header: {
                    Text("Voldoen wij aan de huureis?")
                } footer: {
                    Text("Vul het inkomen bruto per maand in. De bedragen blijven op deze iPhone. Van spaargeld telt 10 procent per jaar mee. Niet elke verhuurder doet dat, dus vraag het na.")
                }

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
                } header: {
                    Text("Meldingen")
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
            .navigationTitle("Instellingen")
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Klaar") { typt = false }
                }
            }
        }
    }

    private func bedrag(_ naam: String, _ waarde: Binding<Double?>) -> some View {
        LabeledContent(naam) {
            TextField("€ 0", value: waarde, format: .number.precision(.fractionLength(0...2)).locale(Locale(identifier: "nl_NL")))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .focused($typt)
        }
    }
}
