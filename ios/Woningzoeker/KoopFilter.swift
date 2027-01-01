import SwiftUI

/// Filters, volgorde en maandlasten voor koopwoningen. Alles blijft op dit toestel.
struct KoopFilter: Codable, Equatable {
    enum Soort: String, Codable, CaseIterable { case alles = "Alles", appartement = "Appartement", huis = "Huis" }
    enum Klus: String, Codable, CaseIterable { case alles = "Maakt niet uit", geen = "Geen kluswoningen", alleen = "Alleen kluswoningen" }
    enum Grond: String, Codable, CaseIterable { case alles = "Maakt niet uit", eigen = "Alleen eigen grond", vrij = "Eigen grond of afgekocht" }
    enum Label: String, Codable, CaseIterable { case alles = "Maakt niet uit", a = "A", b = "B of beter", c = "C of beter", d = "D of beter" }
    enum Volgorde: String, Codable, CaseIterable {
        case vasteKosten = "Laagste vaste kosten", nieuwste = "Nieuwste eerst", prijs = "Laagste prijs", perMeter = "Laagste prijs per m²", grootste = "Grootste eerst", maandlast = "Laagste maandlast"
    }

    var plaatsen: Set<String> = []
    var hoogstePrijs: Double?
    var hoogsteVve: Double?
    var kleinsteM2: Double?
    var slaapkamers = 2
    var soort = Soort.alles
    var klus = Klus.alles
    var grond = Grond.alles
    var label = Label.alles
    var volgorde = Volgorde.vasteKosten
    var rente = 4.25
    var eigenGeld: Double?

    /// Hoeveel filters er aanstaan, zonder de volgorde en de maandlasten.
    var aantal: Int {
        [!plaatsen.isEmpty, hoogstePrijs != nil, hoogsteVve != nil, kleinsteM2 != nil, slaapkamers > 2,
         soort != .alles, klus != .alles, grond != .alles, label != .alles].filter { $0 }.count
    }

    mutating func wis() {
        self = KoopFilter(volgorde: volgorde, rente: rente, eigenGeld: eigenGeld)
    }

    func pasToe(_ woningen: [Koopwoning]) -> [Koopwoning] {
        woningen.filter(past).sorted { a, b in
            switch volgorde {
            case .vasteKosten: a.rang < b.rang
            case .nieuwste: (a.op_funda ?? a.eerst_gezien, b.rang) > (b.op_funda ?? b.eerst_gezien, a.rang)
            case .prijs: (a.prijs, a.rang) < (b.prijs, b.rang)
            case .perMeter: a.prijsPerMeter < b.prijsPerMeter
            case .grootste: (a.m2, b.rang) > (b.m2, a.rang)
            case .maandlast: maandlast(a) < maandlast(b)
            }
        }
    }

    private func past(_ w: Koopwoning) -> Bool {
        if !plaatsen.isEmpty, !plaatsen.contains(w.plaats) { return false }
        if let hoogstePrijs, w.prijs > hoogstePrijs { return false }
        if let hoogsteVve, (w.vve ?? .infinity) > hoogsteVve { return false }
        if let kleinsteM2, w.m2 < kleinsteM2 { return false }
        if w.slaapkamers < slaapkamers { return false }
        if soort != .alles, w.isHuis != (soort == .huis) { return false }
        if klus != .alles, w.isKlus != (klus == .alleen) { return false }
        let pacht = w.erfpacht?.lowercased() ?? ""
        let eigen = pacht.contains("eigen grond")
        if grond == .eigen, !eigen { return false }
        if grond == .vrij, !eigen, !pacht.contains("afgekocht") { return false }
        if label != .alles {
            guard let letter = w.energielabel?.prefix(1), letter <= label.rawValue.prefix(1) else { return false }
        }
        return true
    }

    /// Bruto hypotheeklast per maand: annuïteit over 30 jaar.
    func hypotheek(_ w: Koopwoning) -> Double {
        let lening = max(0, w.prijs - (eigenGeld ?? 0))
        let maandrente = rente / 1200
        guard maandrente > 0 else { return lening / 360 }
        return lening * maandrente / (1 - pow(1 + maandrente, -360))
    }

    func maandlast(_ w: Koopwoning) -> Double { hypotheek(w) + (w.vve ?? 0) }
}

/// Knop boven de koopwoningen, met het aantal filters dat aanstaat.
struct FilterKnop: View {
    @Environment(Winkel.self) private var winkel
    @State private var isOpen = false

    var body: some View {
        let aantal = winkel.filter.aantal
        HStack {
            Button { isOpen = true } label: {
                Label(aantal == 0 ? "Filter en sorteer" : "Filter en sorteer (\(aantal))", systemImage: "line.3.horizontal.decrease.circle")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            Spacer()
            Text("\(winkel.gefilterdeKoop.count) van \(winkel.openKoop.count)").foregroundStyle(.secondary).monospacedDigit()
                .accessibilityLabel("\(winkel.gefilterdeKoop.count) van \(winkel.openKoop.count) koopwoningen")
        }
        .sheet(isPresented: $isOpen) { FilterView() }
    }
}

struct FilterView: View {
    @Environment(Winkel.self) private var winkel
    @Environment(\.dismiss) private var sluit
    @FocusState private var typt: Bool

    private var plaatsen: [(naam: String, aantal: Int)] {
        Dictionary(grouping: winkel.openKoop, by: \.plaats)
            .map { (naam: $0.key, aantal: $0.value.count) }
            .sorted { ($1.aantal, $0.naam) < ($0.aantal, $1.naam) }
    }

    var body: some View {
        @Bindable var winkel = winkel
        NavigationStack {
            Form {
                Section("Volgorde") {
                    keuze("Sorteer op", $winkel.filter.volgorde)
                }
                Section {
                    ForEach(plaatsen, id: \.naam) { plaats in
                        Toggle("\(plaats.naam) (\(plaats.aantal))", isOn: Binding {
                            winkel.filter.plaatsen.contains(plaats.naam)
                        } set: { aan in
                            if aan { winkel.filter.plaatsen.insert(plaats.naam) } else { winkel.filter.plaatsen.remove(plaats.naam) }
                        })
                    }
                } header: {
                    Text("Plaats")
                } footer: {
                    Text("Staat er niets aan, dan zie je alle plaatsen.")
                }
                Section("Prijs en grootte") {
                    bedrag("Hoogste prijs", $winkel.filter.hoogstePrijs, "Geen grens")
                    bedrag("Hoogste VvE per maand", $winkel.filter.hoogsteVve, "Geen grens")
                    bedrag("Minimaal aantal m²", $winkel.filter.kleinsteM2, "Geen grens")
                    Stepper("Minimaal \(winkel.filter.slaapkamers) slaapkamers", value: $winkel.filter.slaapkamers, in: 2...4)
                }
                Section("Soort woning") {
                    keuze("Type", $winkel.filter.soort)
                    keuze("Kluswoning", $winkel.filter.klus)
                    keuze("Grond", $winkel.filter.grond)
                    keuze("Energielabel", $winkel.filter.label)
                }
                Section {
                    LabeledContent("Rente") {
                        TextField("4,25", value: $winkel.filter.rente, format: .number.precision(.fractionLength(0...2)).locale(Locale(identifier: "nl_NL")))
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing).focused($typt)
                        Text("%")
                    }
                    bedrag("Eigen geld voor de koopsom", $winkel.filter.eigenGeld, "€ 0")
                } header: {
                    Text("Maandlasten")
                } footer: {
                    Text("Een ruwe schatting: bruto hypotheek over 30 jaar plus de VvE. De rente is een voorbeeld, vul zelf de actuele rente in. Erfpacht, verzekeringen, belastingen, onderhoud en energie komen er nog bij. Dit is geen hypotheekadvies.")
                }
                if winkel.filter.aantal > 0 {
                    Button("Wis alle filters", role: .destructive) { winkel.filter.wis() }
                }
            }
            .navigationTitle("Koopwoningen")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Toon \(winkel.gefilterdeKoop.count)") { sluit() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Klaar") { typt = false }
                }
            }
        }
    }

    private func keuze<T: CaseIterable & Hashable & RawRepresentable>(_ naam: String, _ waarde: Binding<T>) -> some View where T.RawValue == String, T.AllCases: RandomAccessCollection {
        Picker(naam, selection: waarde) {
            ForEach(T.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
    }

    private func bedrag(_ naam: String, _ waarde: Binding<Double?>, _ leeg: String) -> some View {
        LabeledContent(naam) {
            TextField(leeg, value: waarde, format: .number.precision(.fractionLength(0)).locale(Locale(identifier: "nl_NL")))
                .keyboardType(.numberPad).multilineTextAlignment(.trailing).focused($typt)
        }
    }
}
