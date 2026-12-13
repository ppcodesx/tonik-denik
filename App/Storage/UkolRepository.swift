import Foundation

/// Úložiště úkolů. Za tímto protokolem lze později doplnit jiné úložiště (např. CloudKit).
protocol UkolRepository: AnyObject {
    /// Načte všechny úkoly včetně těch s příznakem `smazano`.
    func nactiVse() throws -> [Ukol]
    /// Uloží (vytvoří nebo přepíše) jeden úkol.
    func uloz(_ ukol: Ukol) throws
    /// Fyzicky odstraní úkoly smazané před datem `pred`. Vrací jejich počet.
    @discardableResult
    func vycistiSmazane(pred: Date) throws -> Int
}

enum JSONKodovani {
    static func koder() -> JSONEncoder {
        let koder = JSONEncoder()
        koder.dateEncodingStrategy = .iso8601
        koder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return koder
    }

    static func dekoder() -> JSONDecoder {
        let dekoder = JSONDecoder()
        dekoder.dateDecodingStrategy = .iso8601
        return dekoder
    }
}

/// Úložiště rozvrhu (`rozvrh.json`).
protocol RozvrhRepository: AnyObject {
    /// Vrací `nil`, pokud rozvrh ještě nebyl uložen.
    func nactiRozvrh() throws -> Rozvrh?
    func ulozRozvrh(_ rozvrh: Rozvrh) throws
}
