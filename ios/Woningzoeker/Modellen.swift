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
    let verhuurder: String
    let reageren_via: String
    let link: String
    let beschikbaar: String?
    let sluit: String?
    let reacties: Int?
    let gecontroleerd: String?
    let notitie: String
    let status: String

    var isOpen: Bool { status == "beschikbaar" && !(sluit.map { $0 < Tijd.nu } ?? false) }
    var kansTekst: String {
        switch kans {
        case "goed": "Goede kans"
        case "redelijk": "Redelijke kans"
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
    let notitie: String
    let status: String

    var isOpen: Bool { status == "beschikbaar" }
}

struct Update: Identifiable, Codable, Sendable {
    let tijd: String
    let samenvatting: String
    let nieuw: [String]
    let weg: [String]

    var id: String { tijd }
}

/// Tijden in de data zijn Nederlandse tijd zonder zone, zoals 2026-12-30T16:40.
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

    static func leesbaar(_ tekst: String) -> String {
        guard let datum = maker("yyyy-MM-dd'T'HH:mm").date(from: tekst) else { return tekst }
        return maker("EEEE d MMMM 'om' HH:mm", nl).string(from: datum)
    }
}

extension Double {
    var euro: String {
        formatted(.currency(code: "EUR").precision(.fractionLength(0)).locale(Locale(identifier: "nl_NL")))
    }
}
