import Foundation
import Observation

/// Haalt de woningen op en onthoudt op welke je hebt gereageerd.
@MainActor
@Observable
final class Winkel {
    private var gepubliceerd: [Huurwoning] = []
    private(set) var koop: [Koopwoning] = []
    private(set) var updates: [Update] = []
    private(set) var fout: String?
    private(set) var isGeladen = false
    private(set) var snel: Snel?
    /// Woningen waarop je hebt gereageerd, met hoe het ermee staat.
    private(set) var voortgang: [String: Voortgang]
    var gereageerd: Set<String> { Set(voortgang.keys) }
    enum HuurVolgorde: String, CaseIterable { case nieuwste = "Nieuwste eerst", kans = "Beste kans eerst" }
    var huurVolgorde: HuurVolgorde {
        didSet { UserDefaults.standard.set(huurVolgorde.rawValue, forKey: Self.huurVolgordeSleutel) }
    }
    var filter: KoopFilter {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(filter), forKey: Self.filterSleutel) }
    }
    /// Wordt alleen op dit toestel bewaard.
    var inkomen: Inkomen {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(inkomen), forKey: Self.inkomenSleutel) }
    }

    /// Of de vinkjes worden gedeeld via de privérepo.
    private(set) var isGekoppeld: Bool
    private(set) var koppelFout: String?
    private(set) var isBezigMetDelen = false
    private var sleutel: String?
    /// Vinkjes die nog gedeeld moeten worden, ook na een herstart.
    private var wachtend: [String: String] {
        didSet { UserDefaults.standard.set(wachtend, forKey: Self.wachtendSleutel) }
    }

    private nonisolated static let bron = URL(string: "https://yannickg95-spec.github.io/woningzoeker/data/")!
    private nonisolated static let snelBron = URL(string: "https://raw.githubusercontent.com/yannickg95-spec/woningzoeker/snel/")!
    private static let gereageerdSleutel = "gereageerd"
    private static let voortgangSleutel = "voortgang"
    private static let wachtendSleutel = "wachtend"
    private static let filterSleutel = "koopfilter"
    private static let inkomenSleutel = "inkomen"
    private static let huurVolgordeSleutel = "huurvolgorde"

    init() {
        // Eerdere versies bewaarden alleen een lijst met vinkjes.
        let vinkjes = UserDefaults.standard.stringArray(forKey: Self.gereageerdSleutel) ?? []
        let bewaardeVoortgang = UserDefaults.standard.dictionary(forKey: Self.voortgangSleutel) as? [String: String]
        let oudeVoortgang = Dictionary(vinkjes.map { ($0, Voortgang.gereageerd) }) { eerste, _ in eerste }
        voortgang = bewaardeVoortgang?.compactMapValues { Voortgang(rawValue: $0) } ?? oudeVoortgang
        wachtend = (UserDefaults.standard.dictionary(forKey: Self.wachtendSleutel) ?? [:]).compactMapValues { (waarde: Any) -> String? in
            if let tekst = waarde as? String { return tekst }
            guard let aan = waarde as? Bool else { return nil }
            return aan ? Voortgang.gereageerd.rawValue : ""
        }
        huurVolgorde = UserDefaults.standard.string(forKey: Self.huurVolgordeSleutel).flatMap { HuurVolgorde(rawValue: $0) } ?? .nieuwste
        filter = UserDefaults.standard.data(forKey: Self.filterSleutel)
            .flatMap { try? JSONDecoder().decode(KoopFilter.self, from: $0) } ?? KoopFilter()
        let bewaardeSleutel = Sleutelhanger.lees()
        sleutel = bewaardeSleutel
        isGekoppeld = bewaardeSleutel != nil
        inkomen = UserDefaults.standard.data(forKey: Self.inkomenSleutel)
            .flatMap { try? JSONDecoder().decode(Inkomen.self, from: $0) } ?? Inkomen()
        // Toon meteen de laatst bewaarde woningen, ook zonder internet.
        if let h: [Huurwoning] = Self.bewaard("woningen"),
           let k: [Koopwoning] = Self.bewaard("koop"),
           let u: [Update] = Self.bewaard("updates") {
            vul(h, k, u)
        }
        snel = Self.bewaard("snel")
    }

    /// De woningen van de site. Zag de snelle controle later dat er een weg is, dan valt hij meteen af.
    var huur: [Huurwoning] {
        guard let snel else { return gepubliceerd }
        let gezien = Dictionary(snel.woningen.map { ($0.id, $0) }) { eerste, _ in eerste }
        return gepubliceerd.map { woning in
            guard let nu = gezien[woning.id] else { return woning }
            var nieuw = woning
            nieuw.weer_open = nu.weer_open
            guard woning.isOpen, nu.status != "open",
                  let gelezen = snel.bronnen[nu.verhuurder]?.gelezen, gelezen > woning.gecontroleerd ?? "" else { return nieuw }
            nieuw.status = "weg"
            nieuw.notitie = "Status bij \(nu.verhuurder): \((nu.stand ?? "niet meer beschikbaar").lowercased())."
            return nieuw
        }
    }

    /// Open woningen waarop je nog niet hebt gereageerd. Huurwoningen met een te hoge huureis komen nergens in beeld.
    var openHuur: [Huurwoning] { open(huur).filter(voldoet) }
    var openKoop: [Koopwoning] { open(koop) }
    var gefilterdeKoop: [Koopwoning] { filter.pasToe(openKoop) }

    /// Alles wat er te huur staat, in de gekozen volgorde.
    var huurLijst: [Huurwoning] {
        let alles = nieuweVondsten + openHuur
        guard huurVolgorde == .nieuwste else { return alles }
        return alles.map { ($0.leeftijd.moment, $0) }.sorted { ($0.0, $1.1.rang) > ($1.0, $0.1.rang) }.map { $0.1 }
    }

    /// Huurwoningen uit de snelle controle die nog niet zijn nagekeken.
    private var vondsten: [Huurwoning] {
        let bekend = Set(huur.filter(\.isOpen).map(\.id))
        var gehad = Set<String>()
        return (snel?.woningen ?? []).filter { $0.isBruikbaar && !bekend.contains($0.id) && gehad.insert($0.id).inserted }
            .map(\.woning).filter(\.isOpen).sorted { ($0.online_sinds ?? $0.eerst_gezien, $0.id) > ($1.online_sinds ?? $1.eerst_gezien, $1.id) }
    }
    private func voldoet(_ woning: Huurwoning) -> Bool { Huureis(woning)?.toets(inkomen)?.uitkomst != .nee }
    var nieuweVondsten: [Huurwoning] { vondsten.filter { !gereageerd.contains($0.id) && voldoet($0) } }

    /// Lopende aanvragen bij MVGM, dat er hoogstens vijf tegelijk toestaat.
    var aanvragenMVGM: Int { gereageerdHuur.filter { $0.isOpen && $0.reageren_via == "ikwilhuren.nu" && voortgang[$0.id] != .afgewezen }.count }
    /// Woningen waarop je hebt gereageerd, ook als ze intussen weg zijn.
    var gereageerdHuur: [Huurwoning] {
        let bekend = Set(huur.map(\.id))
        return gevolgd(huur + vondsten.filter { !bekend.contains($0.id) })
    }
    var gereageerdKoop: [Koopwoning] { gevolgd(koop) }

    private func open<W: Woning>(_ lijst: [W]) -> [W] {
        lijst.filter { $0.isOpen && !gereageerd.contains($0.id) }.sorted { $0.rang < $1.rang }
    }

    private func gevolgd<W: Woning>(_ lijst: [W]) -> [W] {
        lijst.filter { voortgang[$0.id] != nil }.sorted { (plek($0), $0.rang) < (plek($1), $1.rang) }
    }

    /// Uitnodigingen bovenaan, afgewezen en verdwenen woningen onderaan.
    private func plek<W: Woning>(_ woning: W) -> Int {
        switch voortgang[woning.id] {
        case .afgewezen: 4
        case .uitgenodigd: 0
        case .bezichtigd: 1
        default: woning.isOpen ? 2 : 3
        }
    }

    func isKoop(_ id: String) -> Bool { id.hasPrefix("koop-") }
    func adres(_ id: String) -> String? {
        huur.first { $0.id == id }?.adres ?? koop.first { $0.id == id }?.adres ?? snel?.woningen.first { $0.id == id }?.adres
    }

    func wisselGereageerd(_ id: String) {
        zet(id, voortgang[id] == nil ? .gereageerd : nil)
    }

    /// `nil` haalt de woning weg bij Gereageerd.
    func zet(_ id: String, _ stand: Voortgang?) {
        voortgang[id] = stand
        bewaarVoortgang()
        guard sleutel != nil else { return }
        wachtend[id] = stand?.rawValue ?? ""
        Task { await deel() }
    }

    private func bewaarVoortgang() {
        UserDefaults.standard.set(voortgang.mapValues(\.rawValue), forKey: Self.voortgangSleutel)
    }

    /// Koppelt met de privérepo. De vinkjes van dit toestel komen erbij.
    func koppel(_ tekst: String) async {
        let nieuw = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nieuw.isEmpty, !isBezigMetDelen else { return }
        sleutel = nieuw
        wachtend = voortgang.mapValues(\.rawValue)
        await deel()
        if koppelFout != nil {
            let fout = koppelFout
            ontkoppel()
            koppelFout = fout
        } else if Sleutelhanger.bewaar(nieuw) {
            isGekoppeld = true
        } else {
            ontkoppel()
            koppelFout = "De sleutel kon niet worden bewaard op dit toestel."
        }
    }

    func ontkoppel() {
        Sleutelhanger.wis()
        sleutel = nil
        isGekoppeld = false
        koppelFout = nil
        wachtend = [:]
    }

    /// Stuurt nieuwe vinkjes door en haalt die van een ander toestel op.
    func deel() async {
        guard !isBezigMetDelen else { return }
        isBezigMetDelen = true
        defer { isBezigMetDelen = false }
        repeat {
            guard let gebruikt = sleutel else { return }
            let wijzigingen = wachtend
            do {
                var lijst = try await Koppeling(sleutel: gebruikt).verwerk(wijzigingen)
                guard sleutel == gebruikt else { return }
                var rest = wachtend
                for (id, stand) in wijzigingen where rest[id] == stand { rest[id] = nil }
                wachtend = rest
                for (id, stand) in rest { lijst[id] = Voortgang(rawValue: stand) }
                voortgang = lijst
                bewaarVoortgang()
                koppelFout = nil
            } catch is CancellationError {
                return
            } catch let e as URLError {
                if e.code != .cancelled { koppelFout = "Geen verbinding met GitHub. Je vinkjes worden later gedeeld." }
                return
            } catch {
                koppelFout = error.localizedDescription
                return
            }
        } while !wachtend.isEmpty
    }

    func ververs() async {
        if isGekoppeld { Task { await deel() } }
        // De snelle controle is een extra: lukt die niet, dan blijft de rest gewoon werken.
        if let nieuw: Snel = try? await Self.haal("snel", van: Self.snelBron) { snel = nieuw }
        do {
            async let h: [Huurwoning] = Self.haal("woningen")
            async let k: [Koopwoning] = Self.haal("koop")
            async let u: [Update] = Self.haal("updates")
            let (nieuweHuur, nieuweKoop, nieuweUpdates) = try await (h, k, u)
            vul(nieuweHuur, nieuweKoop, nieuweUpdates)
            fout = nil
        } catch is CancellationError {
        } catch let e as URLError where e.code == .cancelled {
        } catch is URLError {
            fout = "Geen verbinding. Je ziet de laatst bewaarde woningen."
        } catch {
            fout = "De woningen konden niet worden gelezen. Probeer het later opnieuw."
        }
    }

    private func vul(_ h: [Huurwoning], _ k: [Koopwoning], _ u: [Update]) {
        gepubliceerd = h
        koop = k
        updates = u.sorted { $0.tijd > $1.tijd }
        isGeladen = true
    }

    private nonisolated static func bestand(_ naam: String) -> URL {
        URL.applicationSupportDirectory.appending(path: "\(naam).json")
    }

    private nonisolated static func haal<T: Decodable & Sendable>(_ naam: String, van plek: URL = bron) async throws -> T {
        var vraag = URLRequest(url: plek.appending(path: "\(naam).json"))
        vraag.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, antwoord) = try await URLSession.shared.data(for: vraag)
        guard (antwoord as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let inhoud = try JSONDecoder().decode(T.self, from: data)
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? data.write(to: bestand(naam), options: .atomic)
        return inhoud
    }

    private nonisolated static func bewaard<T: Decodable>(_ naam: String) -> T? {
        guard let data = try? Data(contentsOf: bestand(naam)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
