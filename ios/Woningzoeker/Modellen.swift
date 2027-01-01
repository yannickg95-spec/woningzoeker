import Foundation

/// Wat huur- en koopwoningen gemeen hebben.
protocol Woning: Identifiable, Sendable {
    var id: String { get }
    var adres: String { get }
    var plaats: String { get }
    var stadsdeel: String? { get }
    var link: String { get }
    var rang: Int { get }
    var isOpen: Bool { get }
    var leeftijd: Leeftijd { get }
}

extension Woning {
    var buurt: String { [plaats, stadsdeel].compactMap { $0 }.joined(separator: " ") }
    var url: URL? { URL(string: link).flatMap { $0.scheme == "https" ? $0 : nil } }
}

struct Huurwoning: Woning, Codable {
    let id: String
    let adres: String
    let plaats: String
    let stadsdeel: String?
    let huur: Double
    let service: Double?
    let m2: Double
    let slaapkamers: Int?
    let kans: String
    let rang: Int
    let inkomenseis: String?
    let factor: [Double]?
    let factor_bron: String?
    let tweede_inkomen: Double?
    let verhuurder: String
    let reageren_via: String
    let link: String
    let beschikbaar: String?
    let sluit: String?
    let reacties: Int?
    let gecontroleerd: String?
    let online_sinds: String?
    let eerst_gezien: String
    var notitie: String
    var status: String
    /// Komt uit de snelle controle: wanneer een bezette woning weer te huur kwam.
    var weer_open: String? = nil

    var leeftijd: Leeftijd { Leeftijd(online: online_sinds, gevonden: eerst_gezien, weerOpen: weer_open) }
    var isOpen: Bool { status == "beschikbaar" && !(sluit.map { $0 < Tijd.nu } ?? false) }
    var kansTekst: String {
        switch kans {
        case "goed": "Goede kans"
        case "redelijk": "Redelijke kans"
        case "gevonden": "Nog niet nagekeken"
        default: "Kleine kans"
        }
    }
}

struct Koopwoning: Woning, Codable {
    let id: String
    let adres: String
    let plaats: String
    let stadsdeel: String?
    let prijs: Double
    let m2: Double
    let slaapkamers: Int
    let vve: Double?
    let stookkosten: Double?
    let erfpacht: String?
    let energielabel: String?
    let bouwjaar: Int?
    let makelaar: String
    let link: String
    let rang: Int
    let gecontroleerd: String?
    let op_funda: String?
    let eerst_gezien: String
    let notitie: String
    let status: String

    var isOpen: Bool { status == "beschikbaar" }
    var leeftijd: Leeftijd { Leeftijd(online: op_funda, gevonden: eerst_gezien) }
    var isKlus: Bool { notitie.hasPrefix("Kluswoning") }
    var isHuis: Bool { vve == 0 }
    var prijsPerMeter: Double { prijs / m2 }
}

/// Hoe het staat met een woning waarop je hebt gereageerd.
enum Voortgang: String, CaseIterable, Identifiable, Sendable {
    case gereageerd, uitgenodigd, bezichtigd, afgewezen

    var id: String { rawValue }
    var naam: String {
        switch self {
        case .gereageerd: "Gereageerd"
        case .uitgenodigd: "Uitgenodigd"
        case .bezichtigd: "Bezichtigd"
        case .afgewezen: "Afgewezen"
        }
    }
}

/// Het resultaat van de snelle controle, die elk half uur bij de verhuurders kijkt.
struct Snel: Codable, Sendable {
    struct Bron: Codable, Sendable { let gelezen: String? }

    let tijd: String
    let bronnen: [String: Bron]
    let woningen: [Vondst]
}

/// Een huurwoning die automatisch is gevonden en nog niet is nagekeken.
struct Vondst: Codable, Sendable {
    let id: String
    let adres: String
    let plaats: String
    let verhuurder: String
    let huur: Double
    let m2: Double
    let slaapkamers: Int?
    let status: String
    let stand: String?
    let reacties: Int?
    let online_sinds: String?
    let sluit: String?
    let link: String
    let eerst_gezien: String
    let op_site: Bool
    let afgekeurd: Bool?
    let let_op: String?
    let factor: [Double]?
    let factor_bron: String?
    let tweede_inkomen: Double?
    let weer_open: String?

    var isBruikbaar: Bool { status == "open" && !op_site && afgekeurd != true }

    var woning: Huurwoning {
        let uitleg = "Automatisch gevonden en nog niet nagekeken. Lees zelf de voorwaarden voordat je reageert."
        return Huurwoning(id: id, adres: adres, plaats: plaats, stadsdeel: nil, huur: huur, service: nil, m2: m2, slaapkamers: slaapkamers,
                          kans: "gevonden", rang: 0, inkomenseis: nil, factor: factor, factor_bron: factor_bron, tweede_inkomen: tweede_inkomen,
                          verhuurder: verhuurder, reageren_via: verhuurder == "MVGM Wonen" ? "ikwilhuren.nu" : "de site van \(verhuurder)",
                          link: link, beschikbaar: nil, sluit: sluit, reacties: reacties, gecontroleerd: nil, online_sinds: online_sinds,
                          eerst_gezien: eerst_gezien, notitie: [uitleg, let_op].compactMap { $0 }.joined(separator: " "), status: "beschikbaar", weer_open: weer_open)
    }
}

struct Update: Identifiable, Codable, Sendable {
    let tijd: String
    let samenvatting: String
    let nieuw: [String]
    let weg: [String]

    var id: String { tijd }
}

/// Tijden in de data zijn Nederlandse tijd zonder zone, zoals 2026-12-30T16:40.
/// Hoe lang een woning al beschikbaar is. Dezelfde regels staan in `app.js`.
struct Leeftijd {
    /// Om op te sorteren: het vroegste moment waarvan we weten dat hij online stond.
    let moment: String
    let dagen: Int
    let tekst: String

    var isVers: Bool { dagen <= 1 }
    var groep: String { dagen <= 1 ? "Vandaag en gisteren" : dagen <= 7 ? "Deze week" : "Langer dan een week" }

    init(online: String?, gevonden: String, weerOpen: String? = nil) {
        let begin = online.map { $0 < String(gevonden.prefix(10)) ? $0 : gevonden } ?? gevonden
        moment = weerOpen ?? begin
        dagen = Tijd.dagen(sinds: moment)
        let aantal = dagen == 1 ? "1 dag" : "\(dagen) dagen"
        let geleden = Tijd.geleden(weerOpen ?? gevonden)
        if weerOpen != nil {
            tekst = "Weer te huur, \(geleden ?? "\(aantal) geleden")"
        } else if online != nil {
            let basis = dagen == 0 ? "Vandaag online gekomen" : dagen == 1 ? "Gisteren online gekomen" : "\(aantal) online"
            tekst = geleden.map { "\(basis), \($0) gevonden" } ?? basis
        } else {
            tekst = geleden.map { "\($0.prefix(1).uppercased())\($0.dropFirst()) gevonden" } ?? "Minstens \(aantal) online"
        }
    }
}

enum Tijd {
    private static let zone = TimeZone(identifier: "Europe/Amsterdam")!
    private static let nl = Locale(identifier: "nl_NL")

    private static func maker(_ formaat: String, _ taal: Locale = Locale(identifier: "en_US_POSIX")) -> DateFormatter {
        let f = DateFormatter()
        f.locale = taal
        f.timeZone = zone
        f.dateFormat = formaat
        return f
    }

    static var nu: String { maker("yyyy-MM-dd'T'HH:mm").string(from: .now) }
    static func datum(_ tekst: String) -> Date? { maker("yyyy-MM-dd'T'HH:mm").date(from: tekst) }

    static func dagen(sinds tekst: String) -> Int {
        guard let begin = maker("yyyy-MM-dd").date(from: String(tekst.prefix(10))) else { return 0 }
        var kalender = Calendar(identifier: .gregorian)
        kalender.timeZone = zone
        return max(0, kalender.dateComponents([.day], from: begin, to: .now).day ?? 0)
    }

    /// Zoals "3 uur geleden", of `nil` als het langer dan een dag geleden is.
    static func geleden(_ tekst: String) -> String? {
        guard let moment = datum(tekst) else { return nil }
        let minuten = max(0, Int(Date.now.timeIntervalSince(moment) / 60))
        if minuten < 2 { return "zojuist" }
        if minuten < 60 { return "\(minuten) minuten geleden" }
        return minuten < 24 * 60 ? "\(minuten / 60) uur geleden" : nil
    }

    /// Alleen de dag, zoals 18 december.
    static func dag(_ tekst: String) -> String {
        guard let datum = maker("yyyy-MM-dd").date(from: String(tekst.prefix(10))) else { return tekst }
        return maker("d MMMM", nl).string(from: datum)
    }

    /// Sinds wanneer een woning online staat en wanneer hij is gevonden.
    static func online(sinds: String?, gevonden: String) -> String {
        "\(sinds.map { "Online sinds \(dag($0))." } ?? "Online sinds: niet vermeld.") Gevonden op \(leesbaar(gevonden))."
    }

    static func leesbaar(_ tekst: String) -> String {
        guard let datum = maker("yyyy-MM-dd'T'HH:mm").date(from: tekst) else { return tekst }
        return maker("EEEE d MMMM 'om' HH:mm", nl).string(from: datum)
    }
}

extension Double {
    var keer: String { formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "nl_NL"))) }
    var euro: String {
        formatted(.currency(code: "EUR").precision(.fractionLength(0)).locale(Locale(identifier: "nl_NL")))
    }
}

/// Bruto bedragen die de gebruiker zelf invult. Ze blijven op dit toestel.
struct Inkomen: Codable, Equatable, Sendable {
    var eerste: Double?
    var tweede: Double?
    var spaargeld: Double?

    var isIngevuld: Bool { (eerste ?? 0) + (tweede ?? 0) > 0 }
}

/// De huureis van een woning, en of iemand eraan voldoet. Dezelfde regels staan in app.js.
struct Huureis {
    enum Uitkomst { case ja, misschien, nee }
    struct Oordeel: Equatable {
        let uitkomst: Uitkomst
        let kop: String
        var uitleg: String
    }

    let tekst: String
    private let factoren: [Double]
    private var laagsteFactor: Double { factoren[0] }
    private let laag: Double
    private let hoog: Double
    private let teltTweede: Double?

    init?(_ woning: Huurwoning) {
        guard let factor = woning.factor, let eerste = factor.first, let laatste = factor.last else { return nil }
        factoren = eerste == laatste ? [eerste] : [eerste, laatste]
        laag = (woning.huur * eerste).rounded(.up)
        hoog = (woning.huur * laatste).rounded(.up)
        teltTweede = woning.tweede_inkomen.map { $0 / 100 }
        let keer = eerste == laatste ? eerste.keer : "\(eerste.keer) tot \(laatste.keer)"
        let bedrag = laag == hoog ? laag.euro : "\(laag.euro) tot \(hoog.euro)"
        var zin = "**Huureis: \(keer) keer de huur.** Dat is \(bedrag) bruto per maand."
        if woning.factor_bron == "gebruikelijk" { zin += " De advertentie noemt geen eis, dit is bij deze verhuurder gebruikelijk." }
        tekst = zin
    }

    func toets(_ inkomen: Inkomen) -> Oordeel? {
        guard inkomen.isIngevuld else { return nil }
        if let teltTweede { return oordeel(inkomen, teltTweede) }
        var vol = oordeel(inkomen, 1)
        let half = oordeel(inkomen, 0.5)
        if (inkomen.tweede ?? 0) > 0, vol.uitkomst != .nee, half.kop != vol.kop {
            vol = Oordeel(uitkomst: half.uitkomst == .nee ? .misschien : vol.uitkomst, kop: vol.kop,
                          uitleg: vol.uitleg + " Vraag of het tweede inkomen helemaal meetelt.")
        }
        return vol
    }

    /// De hoogste kale huur die bij dit inkomen past, voor de factor van deze woning.
    func maximaleHuur(_ inkomen: Inkomen) -> String? {
        guard inkomen.isIngevuld else { return nil }
        let los = ((inkomen.eerste ?? 0) + (inkomen.tweede ?? 0) * (teltTweede ?? 1)).rounded()
        let spaar = (inkomen.spaargeld ?? 0) * 0.1 / 12
        func per(_ som: Double) -> String {
            factoren.map { f in
                (som / f).rounded(.down).euro + (factoren.count > 1 ? " bij \(f.keer) keer" : "")
            }.joined(separator: " en ")
        }
        let bij = factoren.count > 1 ? "" : " bij \(laagsteFactor.keer) keer"
        let zin = "**Jullie maximale huur\(bij): \(per(los)).**"
        return spaar > 0 ? zin + " Met spaargeld: \(per((los + spaar).rounded()))." : zin
    }

    private func oordeel(_ inkomen: Inkomen, _ telt: Double) -> Oordeel {
        let basis = (inkomen.eerste ?? 0) + (inkomen.tweede ?? 0) * telt
        let spaar = (inkomen.spaargeld ?? 0) * 0.1 / 12
        let los = basis.rounded(), met = (basis + spaar).rounded()
        let metSpaargeld = "Jullie hebben \(los.euro) per maand, met spaargeld \(met.euro)."
        if los >= hoog { return Oordeel(uitkomst: .ja, kop: "Ja, jullie voldoen.", uitleg: "Jullie hebben \(los.euro) per maand.") }
        if met >= hoog { return Oordeel(uitkomst: .ja, kop: "Ja, als jullie spaargeld meetelt.", uitleg: metSpaargeld) }
        if los >= laag {
            return Oordeel(uitkomst: .misschien, kop: "Alleen als \(laagsteFactor.keer) keer de huur geldt.",
                           uitleg: spaar > 0 ? metSpaargeld : "Jullie hebben \(los.euro) per maand.")
        }
        if met >= laag {
            return Oordeel(uitkomst: .misschien, kop: "Alleen als \(laagsteFactor.keer) keer de huur geldt en jullie spaargeld meetelt.", uitleg: metSpaargeld)
        }
        return Oordeel(uitkomst: .nee, kop: "Nee, jullie voldoen niet.",
                       uitleg: "Jullie hebben \(met.euro) per maand\(spaar > 0 ? ", met spaargeld erbij" : ""). Dat is \((laag - met).euro) te weinig.")
    }
}
