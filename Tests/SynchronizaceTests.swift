import XCTest
@testable import Ukolnicek

final class SlucovaniTests: XCTestCase {
    let id = UUID()

    private func ukol(_ text: String, upraveno den: Int, smazano: Bool = false) -> Ukol {
        Ukol(id: id, text: text, vytvoreno: datum(2026, 12, 1), upraveno: datum(2026, 12, den),
             smazano: smazano ? datum(2026, 12, den) : nil)
    }

    func testNovejsiNaDiskuVyhraje() {
        let v = Slucovani.sluc(pamet: [ukol("starý", upraveno: 2)], disk: [ukol("nový", upraveno: 3)])
        XCTAssertEqual(v.ukoly.map(\.text), ["nový"])
        XCTAssertEqual(v.kZapisu, [])
    }

    func testNovejsiVPametiSeZapise() {
        let v = Slucovani.sluc(pamet: [ukol("nový", upraveno: 3)], disk: [ukol("starý", upraveno: 2)])
        XCTAssertEqual(v.ukoly.map(\.text), ["nový"])
        XCTAssertEqual(v.kZapisu.map(\.text), ["nový"])
    }

    func testShodnyCasBereDisk() {
        let v = Slucovani.sluc(pamet: [ukol("paměť", upraveno: 3)], disk: [ukol("disk", upraveno: 3)])
        XCTAssertEqual(v.ukoly.map(\.text), ["disk"])
        XCTAssertEqual(v.kZapisu, [])
    }

    func testSmazaniSeSiriJakoNovejsiZmena() {
        let v = Slucovani.sluc(pamet: [ukol("úkol", upraveno: 2)], disk: [ukol("úkol", upraveno: 3, smazano: true)])
        XCTAssertNotNil(v.ukoly.first?.smazano)
    }

    func testStarsiSmazaniNevyhraje() {
        let v = Slucovani.sluc(pamet: [ukol("upraveno později", upraveno: 4)], disk: [ukol("úkol", upraveno: 3, smazano: true)])
        XCTAssertNil(v.ukoly.first?.smazano)
        XCTAssertEqual(v.kZapisu.count, 1)
    }

    func testNovyUkolZJinehoZarizeni() {
        let jiny = Ukol(text: "z iPadu", vytvoreno: datum(2026, 12, 5))
        let v = Slucovani.sluc(pamet: [], disk: [jiny])
        XCTAssertEqual(v.ukoly, [jiny])
    }

    func testChybejiciNaDiskuSeNeprepisuje() {
        // Soubor se ještě nestáhl z iCloudu: zůstane v paměti, ale nezapisuje se.
        let v = Slucovani.sluc(pamet: [ukol("úkol", upraveno: 2)], disk: [])
        XCTAssertEqual(v.ukoly.count, 1)
        XCTAssertEqual(v.kZapisu, [])
    }

    func testUklizeneSmazaneZmizi() {
        let v = Slucovani.sluc(pamet: [ukol("úkol", upraveno: 2, smazano: true)], disk: [])
        XCTAssertEqual(v.ukoly, [])
    }

    func testRozvrhNovejsiVyhraje() {
        let stary = Rozvrh.vychozi(upraveno: datum(2026, 12, 1))
        var novy = Rozvrh.vychozi(upraveno: datum(2026, 12, 2))
        novy.nastav(Predmet.vychozi[0].id, den: .po, hodina: 1)
        XCTAssertEqual(Slucovani.sluc(pamet: stary, disk: novy).rozvrh, novy)
        XCTAssertEqual(Slucovani.sluc(pamet: novy, disk: stary).zapsat, true)
        XCTAssertEqual(Slucovani.sluc(pamet: novy, disk: nil).zapsat, false, "Nestažený soubor nepřepisovat")
    }
}

final class PrenosTests: XCTestCase {
    var koren: URL!

    override func setUpWithError() throws {
        koren = FileManager.default.temporaryDirectory.appendingPathComponent("prenos-\(UUID().uuidString)")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: koren)
    }

    func testPresunDoSdileneSlozky() throws {
        let lokalni = SouborovyUkolRepository(slozka: koren.appendingPathComponent("lokalni"))
        let sdilena = SouborovyUkolRepository(slozka: koren.appendingPathComponent("sdilena"))

        let spolecneId = UUID()
        try lokalni.uloz(Ukol(id: spolecneId, text: "lokálně starší", vytvoreno: datum(2026, 12, 1), upraveno: datum(2026, 12, 2)))
        try lokalni.uloz(Ukol(text: "jen lokálně", vytvoreno: datum(2026, 12, 3)))
        try sdilena.uloz(Ukol(id: spolecneId, text: "ve složce novější", vytvoreno: datum(2026, 12, 1), upraveno: datum(2026, 12, 5)))
        try lokalni.ulozRozvrh(Rozvrh.vychozi(upraveno: datum(2026, 12, 4)))
        try lokalni.ulozKoncept(Koncept(text: "rozepsáno", upraveno: datum(2026, 12, 4), zarizeni: "iPhone"))

        try lokalni.prenes(do: sdilena, smazatZdroj: true)

        XCTAssertEqual(Set(try sdilena.nactiVse().map(\.text)), ["ve složce novější", "jen lokálně"])
        XCTAssertEqual(try sdilena.nactiRozvrh()?.upraveno, datum(2026, 12, 4))
        XCTAssertEqual(sdilena.nactiKoncept()?.text, "rozepsáno")
        XCTAssertEqual(try lokalni.nactiVse(), [], "Lokální úkoly se po přesunu smažou")
        XCTAssertNil(try lokalni.nactiRozvrh())
        XCTAssertNil(lokalni.nactiKoncept())
    }

    func testNovejsiRozvrhVeSlozceZustane() throws {
        let lokalni = SouborovyUkolRepository(slozka: koren.appendingPathComponent("a"))
        let sdilena = SouborovyUkolRepository(slozka: koren.appendingPathComponent("b"))
        try lokalni.ulozRozvrh(Rozvrh.vychozi(upraveno: datum(2026, 12, 1)))
        var novejsi = Rozvrh.vychozi(upraveno: datum(2026, 12, 9))
        novejsi.nastav(Predmet.vychozi[1].id, den: .ct, hodina: 2)
        try sdilena.ulozRozvrh(novejsi)

        try lokalni.prenes(do: sdilena, smazatZdroj: false)
        XCTAssertEqual(try sdilena.nactiRozvrh(), novejsi)
        XCTAssertNotNil(try lokalni.nactiRozvrh(), "Bez mazání zdroj zůstane")
    }

    func testZastupceICloudSePocitaJakoStahovany() throws {
        let slozka = koren.appendingPathComponent("icloud")
        try FileManager.default.createDirectory(at: slozka, withIntermediateDirectories: true)
        try Data().write(to: slozka.appendingPathComponent(".ukol-\(UUID().uuidString.lowercased()).json.icloud"))
        try Data().write(to: slozka.appendingPathComponent(".jiny-soubor.txt.icloud"))
        let repo = SouborovyUkolRepository(slozka: slozka)
        XCTAssertEqual(repo.zahajStahovani(), 1)
        XCTAssertEqual(try repo.nactiVse(), [])
    }

    func testKoncept() throws {
        let repo = SouborovyUkolRepository(slozka: koren)
        XCTAssertNil(repo.nactiKoncept())
        let koncept = Koncept(text: "Naučit se", predmetId: Predmet.vychozi[2].id, termin: datum(2026, 12, 18),
                              vytvoreno: datum(2026, 12, 16, 10, 0), upraveno: datum(2026, 12, 16, 10, 1), zarizeni: "iPad")
        try repo.ulozKoncept(koncept)
        XCTAssertEqual(repo.nactiKoncept(), koncept)
        repo.smazKoncept()
        XCTAssertNil(repo.nactiKoncept())
    }
}

@MainActor
final class DenikSynchronizaceTests: XCTestCase {
    var koren: URL!

    override func setUp() async throws {
        koren = FileManager.default.temporaryDirectory.appendingPathComponent("sync-\(UUID().uuidString)")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: koren)
        SdilenaSlozka.zapomen()
    }

    func testDveZarizeniVeStejneSlozce() throws {
        let slozka = koren.appendingPathComponent("spolecna")
        let iphone = Denik(uloziste: SouborovyUkolRepository(slozka: slozka))
        let ipad = Denik(uloziste: SouborovyUkolRepository(slozka: slozka))

        let ukol = Ukol(text: "Z iPhonu", vytvoreno: datum(2026, 12, 16, 10, 0))
        iphone.uloz(ukol)
        ipad.obnov()
        XCTAssertEqual(ipad.viditelne.map(\.text), ["Z iPhonu"])

        ipad.prepniSplneno(ipad.viditelne[0], ted: datum(2026, 12, 16, 11, 0))
        iphone.obnov()
        XCTAssertEqual(iphone.viditelne.first?.splneno, true)

        iphone.smaz(iphone.viditelne[0], ted: datum(2026, 12, 16, 12, 0))
        ipad.obnov()
        XCTAssertTrue(ipad.viditelne.isEmpty)
    }

    func testRozvrhSeSynchronizuje() throws {
        let slozka = koren.appendingPathComponent("spolecna")
        let iphone = Denik(uloziste: SouborovyUkolRepository(slozka: slozka))
        let ipad = Denik(uloziste: SouborovyUkolRepository(slozka: slozka))
        iphone.zmenRozvrh(ted: datum(2026, 12, 16, 10, 0)) { $0.nastav(Predmet.vychozi[0].id, den: .po, hodina: 1) }
        ipad.obnov()
        XCTAssertEqual(ipad.rozvrh.predmetId(den: .po, hodina: 1), Predmet.vychozi[0].id)
    }

    func testKonceptZJinehoZarizeni() {
        let slozka = koren.appendingPathComponent("spolecna")
        let iphone = Denik(uloziste: SouborovyUkolRepository(slozka: slozka))
        let ipad = Denik(uloziste: SouborovyUkolRepository(slozka: slozka))
        iphone.ulozKoncept(Koncept(text: "Rozepsáno na iPhonu", upraveno: datum(2026, 12, 16, 10, 0), zarizeni: "iPhone"))
        ipad.obnov()
        XCTAssertEqual(ipad.koncept?.text, "Rozepsáno na iPhonu")
        ipad.smazKoncept()
        iphone.obnov()
        XCTAssertNil(iphone.koncept)
    }

    func testVyberSlozkyPresuneLokalniData() throws {
        let lokalni = SouborovyUkolRepository(slozka: koren.appendingPathComponent("lokalni"))
        let denik = Denik(uloziste: lokalni)
        denik.uloz(Ukol(text: "Napsáno před výběrem složky", vytvoreno: datum(2026, 12, 16, 9, 0)))

        let cil = koren.appendingPathComponent("iCloud Drive/Úkolníček")
        try FileManager.default.createDirectory(at: cil, withIntermediateDirectories: true)
        denik.pouzijSlozku(cil)

        XCTAssertNil(denik.chyba)
        XCTAssertEqual(denik.nazevSlozky, "Úkolníček")
        XCTAssertEqual(denik.viditelne.map(\.text), ["Napsáno před výběrem složky"])
        XCTAssertEqual(try SouborovyUkolRepository(slozka: cil).nactiVse().count, 1)
        XCTAssertEqual(try lokalni.nactiVse().count, 0)
    }
}
