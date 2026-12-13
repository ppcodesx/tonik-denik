import Foundation
import Observation
import UIKit

typealias Uloziste = UkolRepository & RozvrhRepository & KonceptRepository

/// Stav aplikace pro obrazovky: úkoly, rozvrh, koncept a synchronizace se složkou.
@MainActor
@Observable
final class Denik {
    private(set) var ukoly: [Ukol] = []
    private(set) var rozvrh: Rozvrh = .vychozi()
    /// Rozepsaný úkol ve sdílené složce (z tohoto nebo jiného zařízení).
    private(set) var koncept: Koncept?
    /// Název vybrané složky, `nil` = data jsou jen v tomto zařízení.
    private(set) var nazevSlozky: String?
    private(set) var posledniSynchronizace: Date?
    /// Kolik souborů iCloud ještě stahuje.
    private(set) var stahuje = 0
    /// Problém se složkou (zobrazí se v seznamu a v Nastavení).
    var chybaSlozky: String?
    /// Text chyby pro uživatele (zobrazí se jako upozornění).
    var chyba: String?

    @ObservationIgnored private var repo: Uloziste

    init(repo: Uloziste, nazevSlozky: String? = nil) {
        self.repo = repo
        self.nazevSlozky = nazevSlozky
        obnov()
    }

    convenience init(uloziste: SouborovyUkolRepository) {
        self.init(repo: uloziste)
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

    // MARK: - Synchronizace

    /// Načte data ze složky a sloučí je s tím, co je v paměti (novější verze vyhrává).
    func obnov() {
        do {
            let vysledek = Slucovani.sluc(pamet: ukoly, disk: try repo.nactiVse())
            for ukol in vysledek.kZapisu {
                try repo.uloz(ukol)
            }
            if vysledek.ukoly != ukoly {
                ukoly = vysledek.ukoly
            }
            try repo.vycistiSmazane(pred: Cas.ted().addingTimeInterval(-30 * 24 * 3600))
        } catch {
            chyba = "Úkoly se nepodařilo načíst. \(error.localizedDescription)"
        }
        do {
            let (novy, zapsat) = Slucovani.sluc(pamet: rozvrh, disk: try repo.nactiRozvrh())
            if zapsat { try repo.ulozRozvrh(novy) }
            if novy != rozvrh { rozvrh = novy }
        } catch {
            chyba = "Rozvrh se nepodařilo načíst. \(error.localizedDescription)"
        }
        let novyKoncept = repo.nactiKoncept()
        if novyKoncept != koncept { koncept = novyKoncept }
        stahuje = (repo as? SouborovyUkolRepository)?.cekajiNaStazeni ?? 0
        posledniSynchronizace = Cas.ted()
    }

    /// Začne používat vybranou složku: uloží přístup, přenese do ní data a dál ukládá tam.
    func pouzijSlozku(_ url: URL) {
        do {
            let pristupna = try SdilenaSlozka.uloz(url)
            let nove = SouborovyUkolRepository(slozka: pristupna)
            if let stare = repo as? SouborovyUkolRepository, stare.slozka.standardizedFileURL != pristupna.standardizedFileURL {
                // Z lokální složky se data přesunou, z jiné sdílené složky jen zkopírují.
                try stare.prenes(do: nove, smazatZdroj: nazevSlozky == nil)
            }
            repo = nove
            nazevSlozky = SdilenaSlozka.nazev
            chybaSlozky = nil
            ukoly = []
            obnov()
        } catch {
            chyba = "Složku se nepodařilo použít. \(error.localizedDescription)"
        }
    }

    // MARK: - Koncept

    func ulozKoncept(_ novy: Koncept) {
        try? repo.ulozKoncept(novy)
        koncept = novy
    }

    func smazKoncept() {
        repo.smazKoncept()
        koncept = nil
    }

    static var typZarizeni: String {
        UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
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
            try repo.ulozRozvrh(novy)
            rozvrh = novy
        } catch {
            chyba = "Rozvrh se nepodařilo uložit. \(error.localizedDescription)"
        }
    }
}

extension Denik {
    /// Pro UI testy (`-uitest`) dočasná složka s ukázkovými daty. Jinak vybraná složka,
    /// a pokud není vybraná nebo dostupná, lokální úložiště v zařízení.
    static func podleProstredi() -> Denik {
        let argumenty = ProcessInfo.processInfo.arguments
        if argumenty.contains("-uitest") {
            let slozka = FileManager.default.temporaryDirectory
                .appendingPathComponent("uitest-\(UUID().uuidString)", isDirectory: true)
            let uloziste = SouborovyUkolRepository(slozka: slozka)
            for ukol in ukazkoveUkoly() {
                try? uloziste.uloz(ukol)
            }
            try? uloziste.ulozRozvrh(ukazkovyRozvrh())
            if argumenty.contains("-uitest-koncept") {
                try? uloziste.ulozKoncept(Koncept(
                    text: "Přinést kartičky se slovíčky",
                    predmetId: Predmet.vychozi[2].id,
                    upraveno: Cas.ted().naSekundy,
                    zarizeni: "iPad"
                ))
            }
            return Denik(uloziste: uloziste)
        }

        let lokalni = SouborovyUkolRepository.lokalni()
        do {
            if let url = try SdilenaSlozka.obnov() {
                let sdilene = SouborovyUkolRepository(slozka: url)
                // Co se uložilo lokálně, když složka nebyla dostupná, se přesune do ní.
                try? lokalni.prenes(do: sdilene, smazatZdroj: true)
                return Denik(repo: sdilene, nazevSlozky: SdilenaSlozka.nazev)
            }
            return Denik(repo: lokalni)
        } catch {
            let denik = Denik(repo: lokalni)
            denik.chybaSlozky = error.localizedDescription
            return denik
        }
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
