import Foundation
import Observation

/// Stav seznamu úkolů pro obrazovky. Čte a zapisuje přes `UkolRepository`.
@MainActor
@Observable
final class Denik {
    private(set) var ukoly: [Ukol] = []
    var predmety: [Predmet] = Predmet.vychozi
    /// Text chyby pro uživatele (zobrazí se jako upozornění).
    var chyba: String?

    @ObservationIgnored private let repo: UkolRepository

    init(repo: UkolRepository) {
        self.repo = repo
        nacti()
    }

    /// Úkoly k zobrazení: bez smazaných, nesplněné nahoře, nejnovější první.
    var viditelne: [Ukol] {
        ukoly.filter { $0.smazano == nil }.sorted(by: Ukol.poradi)
    }

    func predmet(_ id: UUID?) -> Predmet? {
        guard let id else { return nil }
        return predmety.first { $0.id == id }
    }

    func nacti() {
        do {
            ukoly = try repo.nactiVse()
            try repo.vycistiSmazane(pred: Date.now.addingTimeInterval(-30 * 24 * 3600))
        } catch {
            chyba = "Úkoly se nepodařilo načíst. \(error.localizedDescription)"
        }
    }

    /// Uloží nový nebo upravený úkol.
    func uloz(_ ukol: Ukol) {
        do {
            try repo.uloz(ukol)
            if let i = ukoly.firstIndex(where: { $0.id == ukol.id }) {
                ukoly[i] = ukol
            } else {
                ukoly.append(ukol)
            }
        } catch {
            chyba = "Úkol se nepodařilo uložit. \(error.localizedDescription)"
        }
    }

    func prepniSplneno(_ ukol: Ukol, ted: Date = .now) {
        var zmeneny = ukol
        zmeneny.splneno.toggle()
        zmeneny.upraveno = ted.naSekundy
        uloz(zmeneny)
    }

    func smaz(_ ukol: Ukol, ted: Date = .now) {
        var zmeneny = ukol
        zmeneny.smazano = ted.naSekundy
        zmeneny.upraveno = ted.naSekundy
        uloz(zmeneny)
    }
}

extension Denik {
    /// Pro UI testy (`-uitest`) dočasná složka s ukázkovými úkoly, jinak lokální úložiště.
    static func podleProstredi() -> Denik {
        let argumenty = ProcessInfo.processInfo.arguments
        guard argumenty.contains("-uitest") else {
            return Denik(repo: SouborovyUkolRepository.lokalni())
        }
        let slozka = FileManager.default.temporaryDirectory
            .appendingPathComponent("uitest-\(UUID().uuidString)", isDirectory: true)
        let repo = SouborovyUkolRepository(slozka: slozka)
        for ukol in ukazkoveUkoly() {
            try? repo.uloz(ukol)
        }
        return Denik(repo: repo)
    }

    static func ukazkoveUkoly() -> [Ukol] {
        var kalendar = Calendar(identifier: .gregorian)
        kalendar.timeZone = TimeZone(identifier: "Europe/Prague") ?? .current
        func datum(_ den: Int, _ hodina: Int, _ minuta: Int) -> Date {
            kalendar.date(from: DateComponents(year: 2026, month: 12, day: den, hour: hodina, minute: minuta)) ?? .now
        }
        let p = Predmet.vychozi
        return [
            Ukol(text: "Pracovní sešit, strana 42, cvičení 3", predmetId: p[1].id, vytvoreno: datum(11, 13, 40)),
            Ukol(text: "Opsat básničku do sešitu", predmetId: p[0].id, vytvoreno: datum(10, 14, 5),
                 upraveno: datum(10, 18, 20), upravenText: datum(10, 18, 20)),
            Ukol(text: "Přinést fotku z výletu", predmetId: p[3].id, splneno: true, vytvoreno: datum(9, 8, 15),
                 upraveno: datum(11, 7, 30)),
        ]
    }
}
