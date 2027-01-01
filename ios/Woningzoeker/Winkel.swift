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

    private nonisolated static let bron = URL(string: "https://yannickg95-spec.github.io/woningzoeker/data/")!
    private static let sleutel = "gereageerd"
    private static let inkomenSleutel = "inkomen"

    init() {
        gereageerd = Set(UserDefaults.standard.stringArray(forKey: Self.sleutel) ?? [])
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
        if gereageerd.remove(id) == nil { gereageerd.insert(id) }
        UserDefaults.standard.set(gereageerd.sorted(), forKey: Self.sleutel)
    }

    func ververs() async {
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
