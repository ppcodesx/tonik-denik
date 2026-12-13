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

/// Převod času mezi minutami od půlnoci a textem.
enum CasText {
    /// „8:05“ pro zobrazení.
    static func zobraz(_ minuty: Int) -> String {
        String(format: "%d:%02d", minuty / 60, minuty % 60)
    }

    /// „08:05“ pro JSON.
    static func json(_ minuty: Int) -> String {
        String(format: "%02d:%02d", minuty / 60, minuty % 60)
    }

    /// „8:00–8:45“
    static func rozsah(_ od: Int, _ do_: Int) -> String {
        zobraz(od) + "–" + zobraz(do_)
    }

    static func minuty(_ text: String) -> Int? {
        let casti = text.split(separator: ":").compactMap { Int($0) }
        guard casti.count == 2, (0..<24).contains(casti[0]), (0..<60).contains(casti[1]) else { return nil }
        return casti[0] * 60 + casti[1]
    }
}

/// Vyučovací hodina se společným časem pro všechny dny („zvonění“).
/// V JSON se časy zapisují jako „08:00“.
struct Hodina: Codable, Hashable, Identifiable {
    static let vychoziDelka = 45

    var cislo: Int
    /// Minuty od půlnoci.
    var zacatek: Int
    var konec: Int

    var id: Int { cislo }
    var zacatekText: String { CasText.zobraz(zacatek) }
    var rozsahText: String { CasText.rozsah(zacatek, konec) }

    init(cislo: Int, zacatek: Int, konec: Int? = nil) {
        self.cislo = cislo
        self.zacatek = zacatek
        self.konec = konec ?? zacatek + Hodina.vychoziDelka
    }

    private enum CodingKeys: String, CodingKey { case cislo, zacatek, konec }

    init(from decoder: Decoder) throws {
        let k = try decoder.container(keyedBy: CodingKeys.self)
        cislo = try k.decode(Int.self, forKey: .cislo)
        let text = try k.decode(String.self, forKey: .zacatek)
        guard let minuty = CasText.minuty(text) else {
            throw DecodingError.dataCorruptedError(forKey: .zacatek, in: k, debugDescription: "Čas \(text)")
        }
        zacatek = minuty
        // Starší soubory konec neměly (dopočítá se v Rozvrh podle delkaHodiny).
        konec = try k.decodeIfPresent(String.self, forKey: .konec).flatMap(CasText.minuty) ?? minuty + Hodina.vychoziDelka
    }

    func encode(to encoder: Encoder) throws {
        var k = encoder.container(keyedBy: CodingKeys.self)
        try k.encode(cislo, forKey: .cislo)
        try k.encode(CasText.json(zacatek), forKey: .zacatek)
        try k.encode(CasText.json(konec), forKey: .konec)
    }
}

/// Jedna obsazená buňka rozvrhu. Volitelně s vlastním časem jen pro tento den.
struct Bunka: Codable, Hashable {
    var den: Den
    var hodina: Int
    var predmetId: UUID
    var zacatek: Int?
    var konec: Int?

    init(den: Den, hodina: Int, predmetId: UUID, zacatek: Int? = nil, konec: Int? = nil) {
        self.den = den
        self.hodina = hodina
        self.predmetId = predmetId
        self.zacatek = zacatek
        self.konec = konec
    }

    var maVlastniCas: Bool { zacatek != nil && konec != nil }

    private enum CodingKeys: String, CodingKey { case den, hodina, predmetId, zacatek, konec }

    init(from decoder: Decoder) throws {
        let k = try decoder.container(keyedBy: CodingKeys.self)
        den = try k.decode(Den.self, forKey: .den)
        hodina = try k.decode(Int.self, forKey: .hodina)
        predmetId = try k.decode(UUID.self, forKey: .predmetId)
        zacatek = try k.decodeIfPresent(String.self, forKey: .zacatek).flatMap(CasText.minuty)
        konec = try k.decodeIfPresent(String.self, forKey: .konec).flatMap(CasText.minuty)
    }

    func encode(to encoder: Encoder) throws {
        var k = encoder.container(keyedBy: CodingKeys.self)
        try k.encode(den, forKey: .den)
        try k.encode(hodina, forKey: .hodina)
        try k.encode(predmetId, forKey: .predmetId)
        if let zacatek, let konec {
            try k.encode(CasText.json(zacatek), forKey: .zacatek)
            try k.encode(CasText.json(konec), forKey: .konec)
        }
    }
}

/// Hodina v konkrétní den se skutečným časem (společným nebo vlastním).
struct Lekce: Hashable, Identifiable {
    let cislo: Int
    let zacatek: Int
    let konec: Int
    let predmetId: UUID?
    let vlastniCas: Bool

    var id: Int { cislo }
    var rozsahText: String { CasText.rozsah(zacatek, konec) }
}

/// Rozvrh hodin. Na disku je to soubor `rozvrh.json`.
struct Rozvrh: Equatable {
    static let aktualniVerzeSchematu = 2

    var verzeSchematu: Int = Rozvrh.aktualniVerzeSchematu
    var upraveno: Date
    var predmety: [Predmet]
    var hodiny: [Hodina]
    var rozvrh: [Bunka]

    /// Výchozí rozvrh: 6 hodin od 8:00, 45 minut, přestávky 10 minut, prázdné buňky.
    static func vychozi(upraveno: Date = Date(timeIntervalSince1970: 0)) -> Rozvrh {
        Rozvrh(
            upraveno: upraveno,
            predmety: Predmet.vychozi,
            hodiny: Rozvrh.rozpocitejHodiny(pocet: 6, prvniZacatek: 8 * 60, delka: 45, prestavka: 10),
            rozvrh: []
        )
    }

    static func rozpocitejHodiny(pocet: Int, prvniZacatek: Int, delka: Int, prestavka: Int) -> [Hodina] {
        (0..<pocet).map { i in
            let zacatek = prvniZacatek + i * (delka + prestavka)
            return Hodina(cislo: i + 1, zacatek: zacatek, konec: zacatek + delka)
        }
    }

    // MARK: - Čtení

    func predmet(_ id: UUID?) -> Predmet? {
        guard let id else { return nil }
        return predmety.first { $0.id == id }
    }

    func bunka(den: Den, hodina: Int) -> Bunka? {
        rozvrh.first { $0.den == den && $0.hodina == hodina }
    }

    func predmetId(den: Den, hodina: Int) -> UUID? {
        bunka(den: den, hodina: hodina)?.predmetId
    }

    func hodina(_ cislo: Int) -> Hodina? {
        hodiny.first { $0.cislo == cislo }
    }

    /// Hodiny daného dne se skutečnými časy, seřazené podle začátku.
    func lekce(den: Den) -> [Lekce] {
        hodiny.map { hodina in
            let bunka = bunka(den: den, hodina: hodina.cislo)
            let vlastni = bunka?.maVlastniCas == true
            return Lekce(
                cislo: hodina.cislo,
                zacatek: vlastni ? bunka!.zacatek! : hodina.zacatek,
                konec: vlastni ? bunka!.konec! : hodina.konec,
                predmetId: bunka?.predmetId,
                vlastniCas: vlastni
            )
        }
        .sorted { ($0.zacatek, $0.cislo) < ($1.zacatek, $1.cislo) }
    }

    func lekce(den: Den, hodina: Int) -> Lekce? {
        lekce(den: den).first { $0.cislo == hodina }
    }

    // MARK: - Úpravy

    /// Nastaví předmět buňky. Případný vlastní čas buňky zůstane.
    mutating func nastav(_ predmetId: UUID?, den: Den, hodina: Int) {
        let puvodni = bunka(den: den, hodina: hodina)
        rozvrh.removeAll { $0.den == den && $0.hodina == hodina }
        if let predmetId {
            rozvrh.append(Bunka(den: den, hodina: hodina, predmetId: predmetId,
                                zacatek: puvodni?.zacatek, konec: puvodni?.konec))
            rozvrh.sort { ($0.den.rawValue, $0.hodina) < ($1.den.rawValue, $1.hodina) }
        }
    }

    /// Úprava hodiny z editoru: předmět a čas. Čas platí buď pro všechny dny (změní se „zvonění“),
    /// nebo jen pro tento den (uloží se do buňky; vyžaduje předmět).
    mutating func nastavHodinu(den: Den, cislo: Int, predmetId: UUID?, zacatek: Int, konec: Int, jenTentoDen: Bool) {
        rozvrh.removeAll { $0.den == den && $0.hodina == cislo }
        if jenTentoDen, let predmetId {
            rozvrh.append(Bunka(den: den, hodina: cislo, predmetId: predmetId, zacatek: zacatek, konec: konec))
        } else {
            if let i = hodiny.firstIndex(where: { $0.cislo == cislo }) {
                hodiny[i].zacatek = zacatek
                hodiny[i].konec = konec
            }
            if let predmetId {
                rozvrh.append(Bunka(den: den, hodina: cislo, predmetId: predmetId))
            }
        }
        rozvrh.sort { ($0.den.rawValue, $0.hodina) < ($1.den.rawValue, $1.hodina) }
    }

    /// Přidá hodinu 10 minut po konci poslední, stejně dlouhou jako poslední.
    @discardableResult
    mutating func pridejHodinu(prestavka: Int = 10) -> Hodina {
        let posledni = hodiny.max { $0.cislo < $1.cislo }
        let cislo = (posledni?.cislo ?? 0) + 1
        let delka = posledni.map { $0.konec - $0.zacatek } ?? Hodina.vychoziDelka
        let zacatek = posledni.map { $0.konec + prestavka } ?? 8 * 60
        let hodina = Hodina(cislo: cislo, zacatek: zacatek, konec: zacatek + delka)
        hodiny.append(hodina)
        return hodina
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

extension Rozvrh: Codable {
    private enum CodingKeys: String, CodingKey {
        case verzeSchematu, upraveno, predmety, hodiny, rozvrh
        /// Jen ve verzi schématu 1: společná délka hodiny.
        case delkaHodiny
    }

    init(from decoder: Decoder) throws {
        let k = try decoder.container(keyedBy: CodingKeys.self)
        upraveno = try k.decode(Date.self, forKey: .upraveno)
        predmety = try k.decode([Predmet].self, forKey: .predmety)
        hodiny = try k.decode([Hodina].self, forKey: .hodiny)
        rozvrh = try k.decode([Bunka].self, forKey: .rozvrh)
        verzeSchematu = Rozvrh.aktualniVerzeSchematu
        // Převod ze schématu 1: konec hodiny = začátek + společná délka.
        if let delka = try k.decodeIfPresent(Int.self, forKey: .delkaHodiny) {
            hodiny = hodiny.map { Hodina(cislo: $0.cislo, zacatek: $0.zacatek, konec: $0.zacatek + delka) }
        }
    }

    func encode(to encoder: Encoder) throws {
        var k = encoder.container(keyedBy: CodingKeys.self)
        try k.encode(Rozvrh.aktualniVerzeSchematu, forKey: .verzeSchematu)
        try k.encode(upraveno, forKey: .upraveno)
        try k.encode(predmety, forKey: .predmety)
        try k.encode(hodiny, forKey: .hodiny)
        try k.encode(rozvrh, forKey: .rozvrh)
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
