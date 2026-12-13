import XCTest
@testable import Ukolnicek

final class UlozisteTests: XCTestCase {
    var slozka: URL!
    var repo: SouborovyUkolRepository!

    override func setUpWithError() throws {
        slozka = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-\(UUID().uuidString)", isDirectory: true)
        repo = SouborovyUkolRepository(slozka: slozka)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: slozka)
    }

    func testUlozeniANacteni() throws {
        let ukol = Ukol(
            text: "Naučit se slovíčka",
            predmetId: Predmet.vychozi[2].id,
            termin: datum(2026, 12, 14),
            vytvoreno: datum(2026, 12, 13, 16, 55)
        )
        try repo.uloz(ukol)
        XCTAssertEqual(try repo.nactiVse(), [ukol])
    }

    func testFormatSouboru() throws {
        let ukol = Ukol(text: "Test", vytvoreno: datum(2026, 12, 13, 16, 55))
        try repo.uloz(ukol)

        let soubor = slozka.appendingPathComponent("ukol-\(ukol.id.uuidString.lowercased()).json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: soubor.path))

        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: soubor)) as? [String: Any]
        XCTAssertEqual(json?["verzeSchematu"] as? Int, 1)
        XCTAssertEqual(json?["vytvoreno"] as? String, "2026-12-13T15:55:00Z")
        XCTAssertEqual(json?["splneno"] as? Bool, false)
        XCTAssertNil(json?["smazano"], "Nevyplněná pole se do souboru nezapisují")
    }

    func testPrepsaniUkolu() throws {
        var ukol = Ukol(text: "Původní", vytvoreno: datum(2026, 12, 13, 8, 0))
        try repo.uloz(ukol)
        ukol.text = "Nový"
        ukol.upraveno = datum(2026, 12, 13, 9, 0)
        try repo.uloz(ukol)
        XCTAssertEqual(try repo.nactiVse(), [ukol])
    }

    func testPoskozenySouborSePreskoci() throws {
        try repo.uloz(Ukol(text: "Dobrý", vytvoreno: datum(2026, 12, 13)))
        try Data("{nesmysl".utf8).write(to: slozka.appendingPathComponent("ukol-spatny.json"))
        try Data("jiný soubor".utf8).write(to: slozka.appendingPathComponent("poznamka.txt"))
        XCTAssertEqual(try repo.nactiVse().map(\.text), ["Dobrý"])
    }

    func testCisteniSmazanych() throws {
        let stary = Ukol(text: "Smazaný dávno", vytvoreno: datum(2026, 10, 1), smazano: datum(2026, 10, 2))
        let novy = Ukol(text: "Smazaný nedávno", vytvoreno: datum(2026, 12, 1), smazano: datum(2026, 12, 10))
        let zivy = Ukol(text: "Živý", vytvoreno: datum(2026, 12, 1))
        for u in [stary, novy, zivy] { try repo.uloz(u) }

        let odstraneno = try repo.vycistiSmazane(pred: datum(2026, 11, 13))
        XCTAssertEqual(odstraneno, 1)
        XCTAssertEqual(Set(try repo.nactiVse().map(\.text)), ["Smazaný nedávno", "Živý"])
    }
}
