import Foundation
import Security

/// Deelt op welke woningen je hebt gereageerd, via een bestand in een privérepo op GitHub.
/// De openbare website leest dit bestand niet.
struct Koppeling: Sendable {
    enum Fout: LocalizedError {
        case sleutel, geenToegang, onleesbaar, server(Int)

        var errorDescription: String? {
            switch self {
            case .sleutel: "GitHub accepteert de sleutel niet. Misschien is hij verlopen. Maak dan een nieuwe."
            case .geenToegang: "De sleutel kan niet bij de repo woningzoeker-prive. Controleer of de repo bestaat en of de sleutel daar mag lezen en schrijven."
            case .onleesbaar: "Het bestand met je vinkjes is niet te lezen."
            case .server(let code): "GitHub gaf een fout (\(code)). Probeer het later opnieuw."
            }
        }
    }

    /// `woningen` is de volledige lijst. `voortgang` noemt alleen woningen die verder zijn dan "gereageerd".
    private struct Inhoud: Codable { var woningen: [String]; var voortgang: [String: String]? }
    private struct Bestand: Decodable { let content: String; let sha: String }
    private struct Opdracht: Encodable { let message: String; let content: String; let sha: String? }

    private static let adres = URL(string: "https://api.github.com/repos/yannickg95-spec/woningzoeker-prive/contents/gereageerd.json")!

    let sleutel: String

    /// Past de wijzigingen toe op de gedeelde lijst en geeft de nieuwe lijst terug. Een lege tekst haalt een woning weg.
    func verwerk(_ wijzigingen: [String: String]) async throws -> [String: Voortgang] {
        for _ in 0..<3 {
            let (oud, sha) = try await lees()
            var nieuw = oud
            for (id, stand) in wijzigingen { nieuw[id] = Voortgang(rawValue: stand) }
            if sha != nil, nieuw == oud { return nieuw }
            if try await schrijf(nieuw, sha: sha) { return nieuw }
        }
        throw Fout.server(409)
    }

    private func lees() async throws -> ([String: Voortgang], String?) {
        let (data, code) = try await vraag("GET")
        switch code {
        case 200: break
        case 404: return ([:], nil)
        case 401: throw Fout.sleutel
        case 403: throw Fout.geenToegang
        default: throw Fout.server(code)
        }
        guard let bestand = try? JSONDecoder().decode(Bestand.self, from: data),
              let ruw = Data(base64Encoded: bestand.content, options: .ignoreUnknownCharacters),
              let inhoud = try? JSONDecoder().decode(Inhoud.self, from: ruw) else { throw Fout.onleesbaar }
        let stand = inhoud.woningen.map { ($0, inhoud.voortgang?[$0].flatMap(Voortgang.init) ?? .gereageerd) }
        return (Dictionary(stand) { _, laatste in laatste }, bestand.sha)
    }

    /// Geeft `false` als iemand anders het bestand net heeft veranderd.
    private func schrijf(_ lijst: [String: Voortgang], sha: String?) async throws -> Bool {
        let maker = JSONEncoder()
        maker.outputFormatting = [.prettyPrinted, .sortedKeys]
        let verder = lijst.filter { $0.value != .gereageerd }.mapValues(\.rawValue)
        let inhoud = try maker.encode(Inhoud(woningen: lijst.keys.sorted(), voortgang: verder))
        let opdracht = Opdracht(message: "Vinkjes bijgewerkt", content: inhoud.base64EncodedString(), sha: sha)
        let (_, code) = try await vraag("PUT", body: JSONEncoder().encode(opdracht))
        switch code {
        case 200, 201: return true
        case 409, 422: return false
        case 401: throw Fout.sleutel
        case 403, 404: throw Fout.geenToegang
        default: throw Fout.server(code)
        }
    }

    private func vraag(_ methode: String, body: Data? = nil) async throws -> (Data, Int) {
        var vraag = URLRequest(url: Self.adres)
        vraag.httpMethod = methode
        vraag.httpBody = body
        vraag.cachePolicy = .reloadIgnoringLocalCacheData
        vraag.setValue("Bearer \(sleutel)", forHTTPHeaderField: "Authorization")
        vraag.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, antwoord) = try await URLSession.shared.data(for: vraag)
        return (data, (antwoord as? HTTPURLResponse)?.statusCode ?? 0)
    }
}

/// Bewaart de sleutel van GitHub in de sleutelhanger van dit toestel.
enum Sleutelhanger {
    private static let zoek: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "nl.woningzoeker.app",
        kSecAttrAccount as String: "github",
    ]

    static func lees() -> String? {
        var vraag = zoek
        vraag[kSecReturnData as String] = true
        var gevonden: CFTypeRef?
        guard SecItemCopyMatching(vraag as CFDictionary, &gevonden) == errSecSuccess, let data = gevonden as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func bewaar(_ sleutel: String) -> Bool {
        wis()
        var nieuw = zoek
        nieuw[kSecValueData as String] = Data(sleutel.utf8)
        nieuw[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(nieuw as CFDictionary, nil) == errSecSuccess
    }

    static func wis() { SecItemDelete(zoek as CFDictionary) }
}
