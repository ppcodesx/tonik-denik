import Foundation

/// Ukládá každý úkol jako samostatný soubor `ukol-<uuid>.json` do zadané složky.
/// Zápisy jsou atomické a koordinované (`NSFileCoordinator`), aby šly sdílet přes iCloud Drive.
final class SouborovyUkolRepository: UkolRepository {
    let slozka: URL
    private let spravce = FileManager.default

    init(slozka: URL) {
        self.slozka = slozka
    }

    /// Lokální složka v zařízení (Documents), dokud uživatel nevybere sdílenou složku.
    static func lokalni() -> SouborovyUkolRepository {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return SouborovyUkolRepository(slozka: documents)
    }

    static func nazevSouboru(pro id: UUID) -> String {
        "ukol-\(id.uuidString.lowercased()).json"
    }

    func url(pro id: UUID) -> URL {
        slozka.appendingPathComponent(Self.nazevSouboru(pro: id))
    }

    /// Počet souborů, které iCloud při posledním načtení ještě stahoval.
    private(set) var cekajiNaStazeni = 0

    /// Požádá iCloud o stažení souborů aplikace, které jsou ve složce jen jako zástupci
    /// (`.ukol-….json.icloud`) nebo nejsou aktuální. Bez iCloudu nedělá nic.
    @discardableResult
    func zahajStahovani() -> Int {
        guard let polozky = try? spravce.contentsOfDirectory(
            at: slozka,
            includingPropertiesForKeys: [.ubiquitousItemDownloadingStatusKey],
            options: []
        ) else { return 0 }
        var cekajici = 0
        for url in polozky {
            let nazev = url.lastPathComponent
            var skutecny: URL?
            if nazev.hasPrefix("."), nazev.hasSuffix(".icloud") {
                let jmeno = String(nazev.dropFirst().dropLast(".icloud".count))
                if Self.jeSouborAplikace(jmeno) {
                    skutecny = slozka.appendingPathComponent(jmeno)
                }
            } else if Self.jeSouborAplikace(nazev),
                      let stav = try? url.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey])
                        .ubiquitousItemDownloadingStatus,
                      stav != .current {
                skutecny = url
            }
            if let skutecny {
                try? spravce.startDownloadingUbiquitousItem(at: skutecny)
                cekajici += 1
            }
        }
        cekajiNaStazeni = cekajici
        return cekajici
    }

    static func jeSouborAplikace(_ nazev: String) -> Bool {
        (nazev.hasPrefix("ukol-") && nazev.hasSuffix(".json"))
            || nazev == nazevSouboruRozvrhu
            || nazev == nazevSouboruKonceptu
    }

    func nactiVse() throws -> [Ukol] {
        try spravce.createDirectory(at: slozka, withIntermediateDirectories: true)
        zahajStahovani()
        let soubory = try spravce.contentsOfDirectory(at: slozka, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("ukol-") && $0.pathExtension == "json" }
        let dekoder = JSONKodovani.dekoder()
        var ukoly: [Ukol] = []
        for soubor in soubory {
            // Poškozený nebo rozepsaný soubor přeskočíme, ostatní úkoly se načtou.
            guard let data = try? cti(soubor),
                  let ukol = try? dekoder.decode(Ukol.self, from: data) else { continue }
            ukoly.append(ukol)
        }
        return ukoly
    }

    func uloz(_ ukol: Ukol) throws {
        try spravce.createDirectory(at: slozka, withIntermediateDirectories: true)
        let data = try JSONKodovani.koder().encode(ukol)
        try zapis(data, do: url(pro: ukol.id))
    }

    @discardableResult
    func vycistiSmazane(pred datum: Date) throws -> Int {
        var pocet = 0
        for ukol in try nactiVse() {
            guard let smazano = ukol.smazano, smazano < datum else { continue }
            try odstran(url(pro: ukol.id))
            pocet += 1
        }
        return pocet
    }

    // MARK: - Koordinované operace se soubory

    func cti(_ url: URL) throws -> Data {
        var chybaKoordinace: NSError?
        var vysledek: Result<Data, Error> = .failure(CocoaError(.fileReadUnknown))
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &chybaKoordinace) { u in
            vysledek = Result { try Data(contentsOf: u) }
        }
        if let chybaKoordinace { throw chybaKoordinace }
        return try vysledek.get()
    }

    func zapis(_ data: Data, do url: URL) throws {
        var chybaKoordinace: NSError?
        var vysledek: Result<Void, Error> = .success(())
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: .forReplacing, error: &chybaKoordinace) { u in
            vysledek = Result { try data.write(to: u, options: .atomic) }
        }
        if let chybaKoordinace { throw chybaKoordinace }
        try vysledek.get()
    }

    func odstran(_ url: URL) throws {
        var chybaKoordinace: NSError?
        var vysledek: Result<Void, Error> = .success(())
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: .forDeleting, error: &chybaKoordinace) { u in
            vysledek = Result { try FileManager.default.removeItem(at: u) }
        }
        if let chybaKoordinace { throw chybaKoordinace }
        try vysledek.get()
    }
}

extension SouborovyUkolRepository: RozvrhRepository {
    static let nazevSouboruRozvrhu = "rozvrh.json"

    var urlRozvrhu: URL {
        slozka.appendingPathComponent(Self.nazevSouboruRozvrhu)
    }

    func nactiRozvrh() throws -> Rozvrh? {
        guard FileManager.default.fileExists(atPath: urlRozvrhu.path) else { return nil }
        return try JSONKodovani.dekoder().decode(Rozvrh.self, from: cti(urlRozvrhu))
    }

    func ulozRozvrh(_ rozvrh: Rozvrh) throws {
        try FileManager.default.createDirectory(at: slozka, withIntermediateDirectories: true)
        try zapis(JSONKodovani.koder().encode(rozvrh), do: urlRozvrhu)
    }
}

/// Rozepsaný úkol (`koncept.json`).
protocol KonceptRepository: AnyObject {
    func nactiKoncept() -> Koncept?
    func ulozKoncept(_ koncept: Koncept) throws
    func smazKoncept()
}

extension SouborovyUkolRepository: KonceptRepository {
    static let nazevSouboruKonceptu = "koncept.json"

    var urlKonceptu: URL {
        slozka.appendingPathComponent(Self.nazevSouboruKonceptu)
    }

    func nactiKoncept() -> Koncept? {
        guard FileManager.default.fileExists(atPath: urlKonceptu.path),
              let data = try? cti(urlKonceptu) else { return nil }
        return try? JSONKodovani.dekoder().decode(Koncept.self, from: data)
    }

    func ulozKoncept(_ koncept: Koncept) throws {
        try FileManager.default.createDirectory(at: slozka, withIntermediateDirectories: true)
        try zapis(JSONKodovani.koder().encode(koncept), do: urlKonceptu)
    }

    func smazKoncept() {
        guard FileManager.default.fileExists(atPath: urlKonceptu.path) else { return }
        try? odstran(urlKonceptu)
    }
}

extension SouborovyUkolRepository {
    /// Přenese data do jiné složky. U úkolů a rozvrhu vyhrává novější verze; v cílové složce
    /// se nic novějšího nepřepíše. Pokud `smazatZdroj`, zdrojové soubory se po přenosu smažou.
    func prenes(do cil: SouborovyUkolRepository, smazatZdroj: Bool) throws {
        let vCili = Dictionary(try cil.nactiVse().map { ($0.id, $0) }, uniquingKeysWith: { a, b in
            a.upraveno >= b.upraveno ? a : b
        })
        for ukol in try nactiVse() {
            if let jiny = vCili[ukol.id], jiny.upraveno >= ukol.upraveno { continue }
            try cil.uloz(ukol)
        }
        if let rozvrh = try nactiRozvrh() {
            let cilovy = try cil.nactiRozvrh()
            if cilovy == nil || rozvrh.upraveno > cilovy!.upraveno {
                try cil.ulozRozvrh(rozvrh)
            }
        }
        if let koncept = nactiKoncept(), cil.nactiKoncept() == nil {
            try cil.ulozKoncept(koncept)
        }
        guard smazatZdroj else { return }
        for ukol in try nactiVse() {
            try odstran(url(pro: ukol.id))
        }
        if FileManager.default.fileExists(atPath: urlRozvrhu.path) {
            try odstran(urlRozvrhu)
        }
        smazKoncept()
    }
}
