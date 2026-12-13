import XCTest
@testable import Ukolnicek

final class RozvrhTests: XCTestCase {
    func testVychoziCasyHodin() {
        let r = Rozvrh.vychozi()
        XCTAssertEqual(r.hodiny.map(\.zacatekText), ["8:00", "8:55", "9:50", "10:45", "11:40", "12:35"])
        XCTAssertEqual(r.hodiny.first?.rozsahText, "8:00–8:45")
        XCTAssertEqual(r.predmety, Predmet.vychozi)
    }

    func testDenZTextu() {
        XCTAssertEqual(Den(text: "Po"), .po)
        XCTAssertEqual(Den(text: "Út"), .ut)
        XCTAssertEqual(Den(text: "ut"), .ut)
        XCTAssertEqual(Den(text: "ČT"), .ct)
        XCTAssertEqual(Den(text: " Pá "), .pa)
        XCTAssertEqual(Den(text: "pa"), .pa)
        XCTAssertNil(Den(text: "So"))
        XCTAssertNil(Den(text: "pondělí"))
    }

    func testZkratky() {
        XCTAssertEqual(Predmet.navrhniZkratku("Český jazyk"), "ČJ")
        XCTAssertEqual(Predmet.navrhniZkratku("Matematika"), "Mat")
        XCTAssertEqual(Predmet.navrhniZkratku("Informatika"), "Inf")
    }

    func testNastaveniAPrepsaniBunky() {
        var r = Rozvrh.vychozi()
        let (cj, m) = (Predmet.vychozi[0].id, Predmet.vychozi[1].id)
        r.nastav(cj, den: .st, hodina: 2)
        r.nastav(m, den: .st, hodina: 2)
        XCTAssertEqual(r.predmetId(den: .st, hodina: 2), m)
        XCTAssertEqual(r.rozvrh.count, 1)
        r.nastav(nil, den: .st, hodina: 2)
        XCTAssertNil(r.predmetId(den: .st, hodina: 2))
    }

    func testSmazaniPredmetuVyprazdniBunky() {
        var r = Rozvrh.vychozi()
        let m = Predmet.vychozi[1].id
        r.nastav(m, den: .po, hodina: 1)
        r.smazPredmet(m)
        XCTAssertNil(r.predmet(m))
        XCTAssertTrue(r.rozvrh.isEmpty)
    }

    func testPridaniAOdebraniHodiny() {
        var r = Rozvrh.vychozi()
        r.pridejHodinu()
        XCTAssertEqual(r.hodiny.last?.cislo, 7)
        XCTAssertEqual(r.hodiny.last?.zacatekText, "13:30")
        r.nastav(Predmet.vychozi[0].id, den: .po, hodina: 7)
        r.odeberPosledniHodinu()
        XCTAssertEqual(r.hodiny.count, 6)
        XCTAssertTrue(r.rozvrh.isEmpty)
    }

    func testUlozeniANacteniRozvrhu() throws {
        let slozka = FileManager.default.temporaryDirectory.appendingPathComponent("test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: slozka) }
        let repo = SouborovyUkolRepository(slozka: slozka)
        XCTAssertNil(try repo.nactiRozvrh())

        var r = Rozvrh.vychozi(upraveno: datum(2026, 12, 13, 10, 0))
        r.nastav(Predmet.vychozi[0].id, den: .ut, hodina: 1)
        try repo.ulozRozvrh(r)
        XCTAssertEqual(try repo.nactiRozvrh(), r)

        let json = try String(contentsOf: slozka.appendingPathComponent("rozvrh.json"), encoding: .utf8)
        XCTAssertTrue(json.contains("\"zacatek\" : \"08:00\""), json)
        XCTAssertTrue(json.contains("\"den\" : \"Út\""), json)
        XCTAssertTrue(json.contains("\"konec\" : \"08:45\""), json)
        XCTAssertTrue(json.contains("\"verzeSchematu\" : 2"), json)
    }
}

final class RozvrhCasyTests: XCTestCase {
    let cj = Predmet.vychozi[0].id
    let m = Predmet.vychozi[1].id

    func testPrevodStarehoSouboruBezKonce() throws {
        let json = """
        {"verzeSchematu":1,"upraveno":"2026-12-13T10:00:00Z","delkaHodiny":50,
         "predmety":[{"id":"A1A94B50-33DC-43AA-94E9-0BA4CBDE0046","nazev":"Český jazyk","zkratka":"ČJ"}],
         "hodiny":[{"cislo":1,"zacatek":"08:00"},{"cislo":2,"zacatek":"09:00"}],
         "rozvrh":[{"den":"Po","hodina":1,"predmetId":"A1A94B50-33DC-43AA-94E9-0BA4CBDE0046"}]}
        """
        let r = try JSONKodovani.dekoder().decode(Rozvrh.self, from: Data(json.utf8))
        XCTAssertEqual(r.hodiny.map(\.rozsahText), ["8:00–8:50", "9:00–9:50"])
        XCTAssertEqual(r.verzeSchematu, 2)
        XCTAssertEqual(r.predmetId(den: .po, hodina: 1), cj)
    }

    func testCasProVsechnyDny() {
        var r = Rozvrh.vychozi()
        r.nastavHodinu(den: .po, cislo: 1, predmetId: cj, zacatek: 8 * 60 + 10, konec: 8 * 60 + 55, jenTentoDen: false)
        XCTAssertEqual(r.hodina(1)?.rozsahText, "8:10–8:55")
        XCTAssertEqual(r.lekce(den: .ut, hodina: 1)?.rozsahText, "8:10–8:55", "Společný čas platí i v úterý")
        XCTAssertEqual(r.lekce(den: .po, hodina: 1)?.vlastniCas, false)
        XCTAssertEqual(r.predmetId(den: .po, hodina: 1), cj)
    }

    func testCasJenProJedenDen() {
        var r = Rozvrh.vychozi()
        r.nastavHodinu(den: .st, cislo: 2, predmetId: m, zacatek: 9 * 60, konec: 9 * 60 + 50, jenTentoDen: true)
        XCTAssertEqual(r.lekce(den: .st, hodina: 2)?.rozsahText, "9:00–9:50")
        XCTAssertEqual(r.lekce(den: .st, hodina: 2)?.vlastniCas, true)
        XCTAssertEqual(r.lekce(den: .ut, hodina: 2)?.rozsahText, "8:55–9:40", "Ostatní dny beze změny")
        XCTAssertEqual(r.hodina(2)?.rozsahText, "8:55–9:40")

        // Změna předmětu vlastní čas zachová, vypnutí ho zruší.
        r.nastav(cj, den: .st, hodina: 2)
        XCTAssertEqual(r.lekce(den: .st, hodina: 2)?.vlastniCas, true)
        r.nastavHodinu(den: .st, cislo: 2, predmetId: cj, zacatek: 8 * 60 + 55, konec: 9 * 60 + 40, jenTentoDen: false)
        XCTAssertEqual(r.lekce(den: .st, hodina: 2)?.vlastniCas, false)
    }

    func testVolnoBezPredmetu() {
        var r = Rozvrh.vychozi()
        r.nastav(cj, den: .pa, hodina: 3)
        r.nastavHodinu(den: .pa, cislo: 3, predmetId: nil, zacatek: 9 * 60 + 50, konec: 10 * 60 + 35, jenTentoDen: true)
        XCTAssertNil(r.bunka(den: .pa, hodina: 3))
    }

    func testPridanaHodinaNavazujeNaPosledni() {
        var r = Rozvrh.vychozi()
        r.nastavHodinu(den: .po, cislo: 6, predmetId: nil, zacatek: 12 * 60 + 35, konec: 13 * 60 + 25, jenTentoDen: false)
        let nova = r.pridejHodinu()
        XCTAssertEqual(nova.cislo, 7)
        XCTAssertEqual(nova.rozsahText, "13:35–14:25", "10 minut přestávka, stejná délka jako poslední hodina")
    }

    func testVlastniCasVJSON() throws {
        var r = Rozvrh.vychozi()
        r.nastavHodinu(den: .ct, cislo: 1, predmetId: m, zacatek: 7 * 60 + 10, konec: 7 * 60 + 55, jenTentoDen: true)
        let data = try JSONKodovani.koder().encode(r)
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.contains("\"zacatek\" : \"07:10\""), text)
        XCTAssertEqual(try JSONKodovani.dekoder().decode(Rozvrh.self, from: data), r)
    }

    @MainActor
    func testNavrhPodleVlastnihoCasu() {
        var r = Denik.ukazkovyRozvrh()
        // Ve středu začíná 1. hodina (Aj) až v 8:30.
        r.nastavHodinu(den: .st, cislo: 1, predmetId: Predmet.vychozi[2].id,
                       zacatek: 8 * 60 + 30, konec: 9 * 60 + 15, jenTentoDen: true)
        let logika = RozvrhLogika(rozvrh: r, kalendar: prazskyKalendar)
        XCTAssertNil(logika.navrh(ted: datum(2026, 12, 16, 8, 10)), "Ve středu v 8:10 ještě nic neběží")
        XCTAssertEqual(logika.navrh(ted: datum(2026, 12, 16, 9, 20))?.predmet.nazev, "Matematika", "1. hodina skončila v 9:15, 2. běží")
        XCTAssertEqual(logika.navrh(ted: datum(2026, 12, 14, 8, 10))?.predmet.nazev, "Český jazyk", "Pondělí podle společného času")
        XCTAssertEqual(logika.pristiHodina(predmetu: Predmet.vychozi[2].id, po: datum(2026, 12, 16, 8, 20)),
                       datum(2026, 12, 16), "Středeční Aj začíná až v 8:30")
    }
}

/// Logika nad rozvrhem z prototypu. Prosinec 2026: Po 14., Út 15., St 16., Čt 17., Pá 18., So 19., Ne 20.
/// Hodiny: 1. 8:00, 2. 8:55, 3. 9:50, 4. 10:45, 5. 11:40, 6. 12:35 (6. hodina je prázdná), 45 minut.
@MainActor
final class RozvrhLogikaTests: XCTestCase {
    let p = Predmet.vychozi
    var logika: RozvrhLogika!

    override func setUp() async throws {
        logika = RozvrhLogika(rozvrh: Denik.ukazkovyRozvrh(), kalendar: prazskyKalendar)
    }

    private func navrh(_ den: Int, _ h: Int, _ m: Int) -> RozvrhLogika.Navrh? {
        logika.navrh(ted: datum(2026, 12, den, h, m))
    }

    func testNavrhBehemHodiny() {
        XCTAssertEqual(navrh(14, 8, 0)?.predmet.nazev, "Český jazyk")
        XCTAssertEqual(navrh(14, 8, 30)?.popis, "právě teď, 1. hodina")
        XCTAssertEqual(navrh(14, 8, 55)?.predmet.nazev, "Matematika")
        XCTAssertEqual(navrh(16, 10, 0)?.predmet.nazev, "Český jazyk")
        XCTAssertEqual(navrh(16, 10, 0)?.popis, "právě teď, 3. hodina")
    }

    func testNavrhPoKonciHodiny() {
        // 1. hodina skončila v 8:45, 2. začíná v 8:55.
        XCTAssertEqual(navrh(14, 8, 50)?.predmet.nazev, "Český jazyk")
        XCTAssertEqual(navrh(14, 8, 50)?.popis, "před chvílí, 1. hodina")
        // 5. hodina končí 12:25, 6. hodina je prázdná: návrh platí 15 minut.
        XCTAssertEqual(navrh(14, 12, 39)?.predmet.nazev, "Výtvarná výchova")
        XCTAssertNil(navrh(14, 12, 40))
    }

    func testBezNavrhu() {
        XCTAssertNil(navrh(14, 7, 59), "Před vyučováním")
        XCTAssertNil(navrh(14, 15, 0), "Odpoledne")
        XCTAssertNil(navrh(19, 10, 0), "Sobota")
        XCTAssertNil(navrh(20, 8, 30), "Neděle")
    }

    private func pristi(_ predmet: Int, _ den: Int, _ h: Int, _ m: Int) -> Date? {
        logika.pristiHodina(predmetu: p[predmet].id, po: datum(2026, 12, den, h, m))
    }

    func testPristiHodina() {
        let aj = 2, m = 1, cj = 0
        XCTAssertEqual(pristi(aj, 16, 7, 0), datum(2026, 12, 16), "Ještě dnes (St 1. hodina)")
        XCTAssertEqual(pristi(aj, 16, 10, 0), datum(2026, 12, 18), "Dnešní už byla, další v pátek")
        XCTAssertEqual(pristi(aj, 18, 9, 0), datum(2026, 12, 21), "Pátek: hodina právě běží, další v pondělí")
        XCTAssertEqual(pristi(m, 15, 8, 10), datum(2026, 12, 16), "Během hodiny se počítá až ta další")
        XCTAssertEqual(pristi(cj, 19, 10, 0), datum(2026, 12, 21), "Ze soboty na pondělí")
        XCTAssertNil(logika.pristiHodina(predmetu: UUID(), po: datum(2026, 12, 14, 8, 0)), "Předmět není v rozvrhu")
    }

    func testVetaONejblizsiHodine() {
        XCTAssertEqual(logika.vetaONejblizsiHodine(ted: datum(2026, 12, 13, 16, 0)),
                       "Dnes je neděle. Zítra začíná hodinou Český jazyk.")
        XCTAssertEqual(logika.vetaONejblizsiHodine(ted: datum(2026, 12, 14, 8, 30)),
                       "Právě probíhá 1. hodina: Český jazyk.")
        XCTAssertEqual(logika.vetaONejblizsiHodine(ted: datum(2026, 12, 14, 8, 50)),
                       "Další hodina je 2. v 8:55: Matematika.")
        XCTAssertEqual(logika.vetaONejblizsiHodine(ted: datum(2026, 12, 18, 14, 0)),
                       "Dnes už žádná hodina není. V pondělí začíná hodinou Český jazyk.")
        XCTAssertEqual(logika.vetaONejblizsiHodine(ted: datum(2026, 12, 15, 14, 0)),
                       "Dnes už žádná hodina není. Zítra začíná hodinou Angličtina.")

        let prazdny = RozvrhLogika(rozvrh: .vychozi(), kalendar: prazskyKalendar)
        XCTAssertEqual(prazdny.vetaONejblizsiHodine(ted: datum(2026, 12, 14, 8, 0)),
                       "Rozvrh je zatím prázdný. Vyplníte ho tlačítkem Upravit.")
    }

    func testProbihajici() {
        XCTAssertEqual(logika.probihajici(ted: datum(2026, 12, 16, 10, 0))?.hodina, 3)
        XCTAssertNil(logika.probihajici(ted: datum(2026, 12, 16, 8, 50)))
    }
}
