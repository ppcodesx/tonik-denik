import Foundation
import Observation

/// Stav aplikace pro obrazovky: úkoly a rozvrh. Čte a zapisuje přes úložiště.
@MainActor
@Observable
final class Denik {
    private(set) var ukoly: [Ukol] = []
    private(set) var rozvrh: Rozvrh = .vychozi()
    /// Text chyby pro uživatele (zobrazí se jako upozornění).
    var chyba: String?

    @ObservationIgnored private let repo: UkolRepository
    @ObservationIgnored private let rozvrhRepo: RozvrhRepository

    init(repo: UkolRepository, rozvrhRepo: RozvrhRepository) {
        self.repo = repo
        self.rozvrhRepo = rozvrhRepo
        nacti()
    }

    convenience init(uloziste: SouborovyUkolRepository) {
        self.init(repo: uloziste, rozvrhRepo: uloziste)
    }

    var predmety: [Predmet] { rozvrh.predmety }

    var logika: RozvrhLogika { RozvrhLogika(rozvrh: rozvrh) }

    /// Úkoly k zobrazení: bez smazaných, nesplněné nahoře, nejnovější první.
    var viditelne: [Ukol] {
        ukoly.filter { $0.smazano == nil }.sorted(by: Ukol.poradi)
    }

    func predmet(_ id: UUID?) -> Predmet? {
        rozvrh.predmet(id)
    }

    func nacti() {
        do {
            ukoly = try repo.nactiVse()
            try repo.vycistiSmazane(pred: Cas.ted().addingTimeInterval(-30 * 24 * 3600))
        } catch {
            chyba = "Úkoly se nepodařilo načíst. \(error.localizedDescription)"
        }
        do {
            if let ulozeny = try rozvrhRepo.nactiRozvrh() {
                rozvrh = ulozeny
            }
        } catch {
            chyba = "Rozvrh se nepodařilo načíst. \(error.localizedDescription)"
        }
    }

    // MARK: - Úkoly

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

    func prepniSplneno(_ ukol: Ukol, ted: Date = Cas.ted()) {
        var zmeneny = ukol
        zmeneny.splneno.toggle()
        zmeneny.upraveno = ted.naSekundy
        uloz(zmeneny)
    }

    func smaz(_ ukol: Ukol, ted: Date = Cas.ted()) {
        var zmeneny = ukol
        zmeneny.smazano = ted.naSekundy
        zmeneny.upraveno = ted.naSekundy
        uloz(zmeneny)
    }

    // MARK: - Rozvrh

    /// Provede úpravu rozvrhu a hned ho uloží.
    func zmenRozvrh(ted: Date = Cas.ted(), _ uprava: (inout Rozvrh) -> Void) {
        var novy = rozvrh
        uprava(&novy)
        guard novy != rozvrh else { return }
        novy.upraveno = ted.naSekundy
        do {
            try rozvrhRepo.ulozRozvrh(novy)
            rozvrh = novy
        } catch {
            chyba = "Rozvrh se nepodařilo uložit. \(error.localizedDescription)"
        }
    }
}

extension Denik {
    /// Pro UI testy (`-uitest`) dočasná složka s ukázkovými daty, jinak lokální úložiště.
    static func podleProstredi() -> Denik {
        let argumenty = ProcessInfo.processInfo.arguments
        guard argumenty.contains("-uitest") else {
            return Denik(uloziste: SouborovyUkolRepository.lokalni())
        }
        let slozka = FileManager.default.temporaryDirectory
            .appendingPathComponent("uitest-\(UUID().uuidString)", isDirectory: true)
        let uloziste = SouborovyUkolRepository(slozka: slozka)
        for ukol in ukazkoveUkoly() {
            try? uloziste.uloz(ukol)
        }
        try? uloziste.ulozRozvrh(ukazkovyRozvrh())
        return Denik(uloziste: uloziste)
    }

    static func ukazkoveUkoly() -> [Ukol] {
        let kalendar = CasoveStitky.kalendar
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

    /// Rozvrh z prototypu (design/proto.html).
    static func ukazkovyRozvrh() -> Rozvrh {
        var r = Rozvrh.vychozi()
        let p = Predmet.vychozi
        let (cj, m, aj, prv, tv, hv, vv) = (p[0].id, p[1].id, p[2].id, p[3].id, p[4].id, p[5].id, p[6].id)
        let radky: [[UUID]] = [
            [cj, m, aj, cj, m],
            [m, cj, m, prv, aj],
            [aj, prv, cj, m, tv],
            [tv, hv, prv, vv, cj],
            [vv, aj, hv, tv, prv],
        ]
        for (i, radek) in radky.enumerated() {
            for (j, predmet) in radek.enumerated() {
                r.nastav(predmet, den: Den.allCases[j], hodina: i + 1)
            }
        }
        return r
    }
}
