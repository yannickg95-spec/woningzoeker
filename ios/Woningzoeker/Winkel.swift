import Foundation
import Observation

/// Haalt de woningen op en onthoudt op welke je hebt gereageerd.
@MainActor
@Observable
final class Winkel {
    private(set) var huur: [Huurwoning] = []
    private(set) var koop: [Koopwoning] = []
    private(set) var updates: [Update] = []
    private(set) var fout: String?
    private(set) var isGeladen = false
    private(set) var gereageerd: Set<String>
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
    private var wachtend: [String: Bool] {
        didSet { UserDefaults.standard.set(wachtend, forKey: Self.wachtendSleutel) }
    }

    private nonisolated static let bron = URL(string: "https://yannickg95-spec.github.io/woningzoeker/data/")!
    private static let gereageerdSleutel = "gereageerd"
    private static let wachtendSleutel = "wachtend"
    private static let inkomenSleutel = "inkomen"

    init() {
        gereageerd = Set(UserDefaults.standard.stringArray(forKey: Self.gereageerdSleutel) ?? [])
        wachtend = UserDefaults.standard.dictionary(forKey: Self.wachtendSleutel) as? [String: Bool] ?? [:]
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
    }

    /// Open woningen waarop je nog niet hebt gereageerd.
    var openHuur: [Huurwoning] { open(huur) }
    var openKoop: [Koopwoning] { open(koop) }
    /// Woningen waarop je hebt gereageerd, ook als ze intussen weg zijn.
    var gereageerdHuur: [Huurwoning] { gevolgd(huur) }
    var gereageerdKoop: [Koopwoning] { gevolgd(koop) }

    private func open<W: Woning>(_ lijst: [W]) -> [W] {
        lijst.filter { $0.isOpen && !gereageerd.contains($0.id) }.sorted { $0.rang < $1.rang }
    }

    private func gevolgd<W: Woning>(_ lijst: [W]) -> [W] {
        lijst.filter { gereageerd.contains($0.id) }.sorted { ($0.isOpen ? 0 : 1, $0.rang) < ($1.isOpen ? 0 : 1, $1.rang) }
    }

    func isNieuw(_ id: String) -> Bool { updates.first?.nieuw.contains(id) ?? false }
    func isKoop(_ id: String) -> Bool { id.hasPrefix("koop-") }
    func adres(_ id: String) -> String? {
        huur.first { $0.id == id }?.adres ?? koop.first { $0.id == id }?.adres
    }

    func wisselGereageerd(_ id: String) {
        let aan = !gereageerd.contains(id)
        if aan { gereageerd.insert(id) } else { gereageerd.remove(id) }
        bewaarGereageerd()
        guard sleutel != nil else { return }
        wachtend[id] = aan
        Task { await deel() }
    }

    private func bewaarGereageerd() {
        UserDefaults.standard.set(gereageerd.sorted(), forKey: Self.gereageerdSleutel)
    }

    /// Koppelt met de privérepo. De vinkjes van dit toestel komen erbij.
    func koppel(_ tekst: String) async {
        let nieuw = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nieuw.isEmpty, !isBezigMetDelen else { return }
        sleutel = nieuw
        wachtend = Dictionary(uniqueKeysWithValues: gereageerd.map { ($0, true) })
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
                for (id, aan) in wijzigingen where rest[id] == aan { rest[id] = nil }
                wachtend = rest
                for (id, aan) in rest {
                    if aan { lijst.insert(id) } else { lijst.remove(id) }
                }
                gereageerd = lijst
                bewaarGereageerd()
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
        huur = h
        koop = k
        updates = u.sorted { $0.tijd > $1.tijd }
        isGeladen = true
    }

    private nonisolated static func bestand(_ naam: String) -> URL {
        URL.applicationSupportDirectory.appending(path: "\(naam).json")
    }

    private nonisolated static func haal<T: Decodable & Sendable>(_ naam: String) async throws -> T {
        var vraag = URLRequest(url: bron.appending(path: "\(naam).json"))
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
