import SwiftUI

extension Color {
    static let bord = Color(red: 0.08, green: 0.25, blue: 0.55)
    static let vlak = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.094, green: 0.133, blue: 0.173, alpha: 1)
        : UIColor(red: 0.894, green: 0.918, blue: 0.933, alpha: 1) })
}

/// Een Amsterdams straatnaambord.
struct Straatnaambord: View {
    let adres: String
    let buurt: String

    var body: some View {
        VStack(spacing: 2) {
            Text(adres).font(.title2.weight(.semibold)).fontWidth(.condensed).multilineTextAlignment(.center)
            Text(buurt).font(.subheadline)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(14)
        .background {
            RoundedRectangle(cornerRadius: 5).fill(Color.bord)
            RoundedRectangle(cornerRadius: 3).strokeBorder(.white, lineWidth: 2).padding(3)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Hoe lang de woning al online staat, direct onder het naambord.
private struct LeeftijdTekst: View {
    let leeftijd: Leeftijd

    var body: some View {
        Label(leeftijd.tekst, systemImage: "clock").bold().foregroundStyle(leeftijd.isVers ? Color.green : Color.primary)
    }
}

private struct Kop: View {
    let bedrag: String
    let toelichting: String
    let feiten: [String]
    let isNieuw: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(bedrag).font(.title2.bold()).monospacedDigit().fixedSize()
                Text(toelichting).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if isNieuw { Text("Nieuw").bold().foregroundStyle(.red) }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { rijen }
                VStack(alignment: .leading, spacing: 2) { rijen }
            }
        }
    }

    private var rijen: some View {
        ForEach(feiten, id: \.self) { Text($0).fixedSize() }
    }
}

private struct Acties<W: Woning>: View {
    let woning: W
    @Environment(Winkel.self) private var winkel

    var body: some View {
        let stand = winkel.voortgang[woning.id]
        VStack(alignment: .leading, spacing: 8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { knoppen(stand != nil) }
                VStack(alignment: .leading, spacing: 12) { knoppen(stand != nil) }
            }
            if let stand {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 16) { voortgang(stand) }
                    VStack(alignment: .leading, spacing: 12) { voortgang(stand) }
                }
            }
        }
        .padding(.top, 6)
    }

    @ViewBuilder private func voortgang(_ stand: Voortgang) -> some View {
        let afgewezen = stand == .afgewezen
        Button { winkel.zet(woning.id, afgewezen ? .gereageerd : .afgewezen) } label: {
            Label("Afgewezen", systemImage: afgewezen ? "xmark.square.fill" : "square")
        }
        .tint(.red)
        .frame(minHeight: 44)
        .accessibilityAddTraits(afgewezen ? .isSelected : [])
        if !afgewezen {
            Menu {
                Picker("Hoe staat het ervoor?", selection: Binding { stand } set: { winkel.zet(woning.id, $0) }) {
                    ForEach(Voortgang.allCases.filter { $0 != .afgewezen }) { Text($0.naam).tag($0) }
                }
            } label: {
                Label("Stand: \(stand.naam.lowercased())", systemImage: "chevron.up.chevron.down")
            }
            .frame(minHeight: 44)
        }
    }

    @ViewBuilder private func knoppen(_ klaar: Bool) -> some View {
        if let url = woning.url {
            Link("Bekijk de advertentie", destination: url).buttonStyle(.borderedProminent).controlSize(.large)
        }
        Button { winkel.wisselGereageerd(woning.id) } label: {
            Label("Gereageerd", systemImage: klaar ? "checkmark.square.fill" : "square")
        }
        .frame(minHeight: 44)
        .accessibilityAddTraits(klaar ? .isSelected : [])
    }
}

/// Hoeveel keer de huur er wordt gevraagd, en of het ingevulde inkomen genoeg is.
private struct HuureisTekst: View {
    let woning: Huurwoning
    @Environment(Winkel.self) private var winkel

    var body: some View {
        if let eis = Huureis(woning) {
            Text(opgemaakt(eis.tekst))
            if let oordeel = eis.toets(winkel.inkomen) {
                Text("\(Text(oordeel.kop).bold().foregroundStyle(kleur(oordeel.uitkomst))) \(oordeel.uitleg)")
            } else {
                Text("Vul bij Instellingen jullie inkomen in om te zien of jullie voldoen.").foregroundStyle(.secondary)
            }
            if let hoogste = eis.maximaleHuur(winkel.inkomen) {
                Text(opgemaakt(hoogste))
            }
        } else if let eis = woning.inkomenseis {
            Text("Huureis: \(eis).".replacingOccurrences(of: "€ ", with: "€\u{00A0}"))
        }
    }

    private func opgemaakt(_ tekst: String) -> AttributedString {
        (try? AttributedString(markdown: tekst)) ?? AttributedString(tekst)
    }

    private func kleur(_ uitkomst: Huureis.Uitkomst) -> Color {
        switch uitkomst {
        case .ja: .green
        case .misschien: .primary
        case .nee: .red
        }
    }
}

struct HuurKaart: View {
    let woning: Huurwoning

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Straatnaambord(adres: woning.adres, buurt: woning.buurt)
            if woning.isOpen { LeeftijdTekst(leeftijd: woning.leeftijd) }
            Kop(bedrag: woning.huur.euro,
                toelichting: woning.service.map { "+ \($0.euro) service" } ?? "service niet vermeld",
                feiten: ["\(woning.m2.formatted()) m²",
                         woning.slaapkamers.map { "\($0) slaapkamers" } ?? "slaapkamers niet vermeld",
                         woning.kansTekst],
                isNieuw: woning.isOpen && woning.leeftijd.isVers)
            if woning.isOpen {
                if let sluit = woning.sluit {
                    Text("Reageer uiterlijk \(Tijd.leesbaar(sluit)).").bold().foregroundStyle(.red)
                }
                if let aantal = woning.reacties {
                    Text("Al \(aantal) aanvragen.").bold().foregroundStyle(.red)
                }
                HuureisTekst(woning: woning)
            } else {
                Text(woning.status == "weg" ? "Niet meer beschikbaar." : "De reactietijd is voorbij.").bold().foregroundStyle(.red)
            }
            Text(woning.notitie)
            Text(details).foregroundStyle(.secondary)
            Text(Tijd.online(sinds: woning.online_sinds, gevonden: woning.eerst_gezien)).foregroundStyle(.secondary)
            Acties(woning: woning)
        }
    }

    private var details: String {
        var delen = ["Verhuurder: \(woning.verhuurder)."]
        if let vanaf = woning.beschikbaar { delen.append("Beschikbaar: \(vanaf).") }
        delen.append("Reageren via \(woning.reageren_via).")
        return delen.joined(separator: " ").replacingOccurrences(of: "€ ", with: "€\u{00A0}")
    }
}

struct KoopKaart: View {
    let woning: Koopwoning
    @Environment(Winkel.self) private var winkel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Straatnaambord(adres: woning.adres, buurt: woning.buurt)
            if woning.isOpen { LeeftijdTekst(leeftijd: woning.leeftijd) }
            Kop(bedrag: woning.prijs.euro, toelichting: "kosten koper",
                feiten: ["\(woning.m2.formatted()) m²", "\(woning.slaapkamers) slaapkamers"]
                    + (woning.energielabel.map { ["Label \($0)"] } ?? []),
                isNieuw: woning.isOpen && woning.leeftijd.isVers)
            if !woning.isOpen {
                Text("Niet meer beschikbaar.").bold().foregroundStyle(.red)
            }
            Text(woning.notitie)
            Text(lasten)
            Text(maandlast).foregroundStyle(.secondary)
            Text("Makelaar: \(woning.makelaar).\(woning.bouwjaar.map { " Bouwjaar: \($0)." } ?? "")").foregroundStyle(.secondary)
            Text(Tijd.online(sinds: woning.op_funda, gevonden: woning.eerst_gezien)).foregroundStyle(.secondary)
            Acties(woning: woning)
        }
    }

    private var maandlast: String {
        let filter = winkel.filter
        let rente = filter.rente.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "nl_NL")))
        let vve = woning.vve == nil ? "nog zonder VvE" : woning.isHuis ? "zonder onderhoud" : "met VvE"
        return "Geschat \(filter.maandlast(woning).euro) bruto per maand: hypotheek bij \(rente)% rente, \(vve)."
    }

    private var lasten: String {
        var vve = "Bijdrage VvE niet vermeld."
        if woning.vve == 0 {
            vve = "Geen VvE."
        } else if let bedrag = woning.vve {
            vve = "Bijdrage VvE: \(bedrag.euro) per maand"
            if let stook = woning.stookkosten { vve += ", plus \(stook.euro) stookkosten" }
            vve += "."
        }
        let pacht = woning.erfpacht.map { $0.prefix(1).lowercased() + $0.dropFirst() } ?? "niet vermeld"
        return "\(vve) Erfpacht: \(pacht)."
    }
}
