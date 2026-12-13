import Foundation

/// Jeden úkol. Na disku je to soubor `ukol-<UUID>.json`.
struct Ukol: Codable, Identifiable, Equatable, Hashable {
    static let aktualniVerzeSchematu = 1

    var verzeSchematu: Int
    var id: UUID
    var text: String
    var predmetId: UUID?
    /// Den, do kdy má být úkol hotový (začátek dne v místním čase).
    var termin: Date?
    var splneno: Bool
    /// Okamžik, kdy se úkol začal psát. Nemění se.
    var vytvoreno: Date
    /// Poslední změna čehokoli (rozhoduje při slučování verzí).
    var upraveno: Date
    /// Poslední změna textu (zobrazuje se jako „Upraveno …“).
    var upravenText: Date?
    /// Příznak smazání; soubor se fyzicky smaže až po 30 dnech.
    var smazano: Date?

    init(
        id: UUID = UUID(),
        text: String,
        predmetId: UUID? = nil,
        termin: Date? = nil,
        splneno: Bool = false,
        vytvoreno: Date,
        upraveno: Date? = nil,
        upravenText: Date? = nil,
        smazano: Date? = nil
    ) {
        self.verzeSchematu = Ukol.aktualniVerzeSchematu
        self.id = id
        self.text = text
        self.predmetId = predmetId
        self.termin = termin
        self.splneno = splneno
        self.vytvoreno = vytvoreno
        self.upraveno = upraveno ?? vytvoreno
        self.upravenText = upravenText
        self.smazano = smazano
    }

    /// Pořadí v seznamu: nesplněné nahoře, v rámci skupiny nejnovější první.
    static func poradi(_ a: Ukol, _ b: Ukol) -> Bool {
        if a.splneno != b.splneno { return !a.splneno }
        if a.vytvoreno != b.vytvoreno { return a.vytvoreno > b.vytvoreno }
        return a.id.uuidString < b.id.uuidString
    }
}

extension Date {
    /// Čas zaokrouhlený dolů na celé sekundy (tak, jak se uloží do JSON).
    var naSekundy: Date {
        Date(timeIntervalSince1970: timeIntervalSince1970.rounded(.down))
    }
}
