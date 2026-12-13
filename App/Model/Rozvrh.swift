import Foundation

/// Školní den. V JSON a CSV se zapisuje zkratkou „Po“, „Út“, „St“, „Čt“, „Pá“.
enum Den: Int, CaseIterable, Codable, Hashable, Identifiable {
    case po = 1, ut, st, ct, pa

    var id: Int { rawValue }

    var zkratka: String {
        switch self {
        case .po: return "Po"
        case .ut: return "Út"
        case .st: return "St"
        case .ct: return "Čt"
        case .pa: return "Pá"
        }
    }

    var nazev: String {
        switch self {
        case .po: return "pondělí"
        case .ut: return "úterý"
        case .st: return "středa"
        case .ct: return "čtvrtek"
        case .pa: return "pátek"
        }
    }

    /// Den z kalendáře (`weekday`: 1 = neděle, 2 = pondělí, …). O víkendu `nil`.
    init?(weekday: Int) {
        self.init(rawValue: weekday - 1)
    }

    /// Přijme „Po“, „po“, „Út“, „Ut“, „ČT“, „Pa“ apod.
    init?(text: String) {
        let klic = text.trimmingCharacters(in: .whitespaces)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs_CZ"))
        switch klic {
        case "po": self = .po
        case "ut": self = .ut
        case "st": self = .st
        case "ct": self = .ct
        case "pa": self = .pa
        default: return nil
        }
    }

    init(from decoder: Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        guard let den = Den(text: text) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Neznámý den \(text)"))
        }
        self = den
    }

    func encode(to encoder: Encoder) throws {
        var kontejner = encoder.singleValueContainer()
        try kontejner.encode(zkratka)
    }
}

/// Vyučovací hodina: pořadí a začátek. Začátek se v JSON zapisuje jako „08:00“.
struct Hodina: Codable, Hashable, Identifiable {
    var cislo: Int
    /// Minuty od půlnoci.
    var zacatek: Int

    var id: Int { cislo }

    var zacatekText: String {
        String(format: "%d:%02d", zacatek / 60, zacatek % 60)
    }

    init(cislo: Int, zacatek: Int) {
        self.cislo = cislo
        self.zacatek = zacatek
    }

    private enum CodingKeys: String, CodingKey { case cislo, zacatek }

    init(from decoder: Decoder) throws {
        let k = try decoder.container(keyedBy: CodingKeys.self)
        cislo = try k.decode(Int.self, forKey: .cislo)
        let text = try k.decode(String.self, forKey: .zacatek)
        let casti = text.split(separator: ":").compactMap { Int($0) }
        guard casti.count == 2 else {
            throw DecodingError.dataCorruptedError(forKey: .zacatek, in: k, debugDescription: "Čas \(text)")
        }
        zacatek = casti[0] * 60 + casti[1]
    }

    func encode(to encoder: Encoder) throws {
        var k = encoder.container(keyedBy: CodingKeys.self)
        try k.encode(cislo, forKey: .cislo)
        try k.encode(String(format: "%02d:%02d", zacatek / 60, zacatek % 60), forKey: .zacatek)
    }
}

/// Jedna obsazená buňka rozvrhu.
struct Bunka: Codable, Hashable {
    var den: Den
    var hodina: Int
    var predmetId: UUID
}

/// Rozvrh hodin. Na disku je to soubor `rozvrh.json`.
struct Rozvrh: Codable, Equatable {
    static let aktualniVerzeSchematu = 1

    var verzeSchematu: Int = Rozvrh.aktualniVerzeSchematu
    var upraveno: Date
    var delkaHodiny: Int
    var predmety: [Predmet]
    var hodiny: [Hodina]
    var rozvrh: [Bunka]

    /// Výchozí rozvrh: 6 hodin od 8:00, 45 minut, přestávky 10 minut, prázdné buňky.
    static func vychozi(upraveno: Date = Date(timeIntervalSince1970: 0)) -> Rozvrh {
        Rozvrh(
            upraveno: upraveno,
            delkaHodiny: 45,
            predmety: Predmet.vychozi,
            hodiny: Rozvrh.rozpocitejHodiny(pocet: 6, prvniZacatek: 8 * 60, delka: 45, prestavka: 10),
            rozvrh: []
        )
    }

    static func rozpocitejHodiny(pocet: Int, prvniZacatek: Int, delka: Int, prestavka: Int) -> [Hodina] {
        (0..<pocet).map { i in
            Hodina(cislo: i + 1, zacatek: prvniZacatek + i * (delka + prestavka))
        }
    }

    // MARK: - Čtení

    func predmet(_ id: UUID?) -> Predmet? {
        guard let id else { return nil }
        return predmety.first { $0.id == id }
    }

    func predmetId(den: Den, hodina: Int) -> UUID? {
        rozvrh.first { $0.den == den && $0.hodina == hodina }?.predmetId
    }

    func hodina(_ cislo: Int) -> Hodina? {
        hodiny.first { $0.cislo == cislo }
    }

    // MARK: - Úpravy

    mutating func nastav(_ predmetId: UUID?, den: Den, hodina: Int) {
        rozvrh.removeAll { $0.den == den && $0.hodina == hodina }
        if let predmetId {
            rozvrh.append(Bunka(den: den, hodina: hodina, predmetId: predmetId))
            rozvrh.sort { ($0.den.rawValue, $0.hodina) < ($1.den.rawValue, $1.hodina) }
        }
    }

    mutating func pridejHodinu(prestavka: Int = 10) {
        let posledni = hodiny.last
        let cislo = (posledni?.cislo ?? 0) + 1
        let zacatek = posledni.map { $0.zacatek + delkaHodiny + prestavka } ?? 8 * 60
        hodiny.append(Hodina(cislo: cislo, zacatek: zacatek))
    }

    mutating func odeberPosledniHodinu() {
        guard hodiny.count > 1, let posledni = hodiny.popLast() else { return }
        rozvrh.removeAll { $0.hodina == posledni.cislo }
    }

    /// Doplní hodiny tak, aby jich bylo alespoň `pocet`.
    mutating func zajistiHodiny(_ pocet: Int) {
        while hodiny.count < pocet { pridejHodinu() }
    }

    @discardableResult
    mutating func pridejPredmet(nazev: String, zkratka: String? = nil) -> Predmet {
        let cistyNazev = nazev.trimmingCharacters(in: .whitespacesAndNewlines)
        let predmet = Predmet(
            id: UUID(),
            nazev: cistyNazev,
            zkratka: (zkratka?.isEmpty == false ? zkratka! : Predmet.navrhniZkratku(cistyNazev))
        )
        predmety.append(predmet)
        return predmet
    }

    mutating func upravPredmet(_ predmet: Predmet) {
        guard let i = predmety.firstIndex(where: { $0.id == predmet.id }) else { return }
        predmety[i] = predmet
    }

    mutating func smazPredmet(_ id: UUID) {
        predmety.removeAll { $0.id == id }
        rozvrh.removeAll { $0.predmetId == id }
    }

    /// Najde předmět podle názvu bez ohledu na velikost písmen a mezery okolo.
    func predmet(nazev: String) -> Predmet? {
        let klic = nazev.trimmingCharacters(in: .whitespaces).lowercased()
        return predmety.first { $0.nazev.lowercased() == klic }
    }
}

extension Predmet {
    /// „Český jazyk“ → „ČJ“, „Matematika“ → „Mat“.
    static func navrhniZkratku(_ nazev: String) -> String {
        let slova = nazev.split(whereSeparator: { $0 == " " || $0 == "-" }).filter { !$0.isEmpty }
        if slova.count > 1 {
            return String(slova.prefix(3).compactMap(\.first)).uppercased()
        }
        return String(nazev.prefix(3)).capitalized
    }
}
