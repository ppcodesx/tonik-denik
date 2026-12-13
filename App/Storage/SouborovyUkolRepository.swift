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

    func nactiVse() throws -> [Ukol] {
        try spravce.createDirectory(at: slozka, withIntermediateDirectories: true)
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

    fileprivate func cti(_ url: URL) throws -> Data {
        var chybaKoordinace: NSError?
        var vysledek: Result<Data, Error> = .failure(CocoaError(.fileReadUnknown))
        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: url, options: [], error: &chybaKoordinace) { u in
            vysledek = Result { try Data(contentsOf: u) }
        }
        if let chybaKoordinace { throw chybaKoordinace }
        return try vysledek.get()
    }

    fileprivate func zapis(_ data: Data, do url: URL) throws {
        var chybaKoordinace: NSError?
        var vysledek: Result<Void, Error> = .success(())
        NSFileCoordinator(filePresenter: nil).coordinate(writingItemAt: url, options: .forReplacing, error: &chybaKoordinace) { u in
            vysledek = Result { try data.write(to: u, options: .atomic) }
        }
        if let chybaKoordinace { throw chybaKoordinace }
        try vysledek.get()
    }

    private func odstran(_ url: URL) throws {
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
