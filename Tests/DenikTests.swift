import XCTest
@testable import Ukolnicek

@MainActor
final class DenikTests: XCTestCase {
    var slozka: URL!

    override func setUp() async throws {
        slozka = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: slozka)
    }

    private func novyDenik() -> Denik {
        Denik(uloziste: SouborovyUkolRepository(slozka: slozka))
    }

    func testPoradiNejnovejsiNahoreSplneneDole() {
        let denik = novyDenik()
        let a = Ukol(text: "A", vytvoreno: datum(2026, 12, 10))
        let b = Ukol(text: "B", vytvoreno: datum(2026, 12, 12))
        let c = Ukol(text: "C", splneno: true, vytvoreno: datum(2026, 12, 13))
        for u in [a, b, c] { denik.uloz(u) }
        XCTAssertEqual(denik.viditelne.map(\.text), ["B", "A", "C"])
    }

    func testSplneniPresuneUkolDolu() {
        let denik = novyDenik()
        let a = Ukol(text: "A", vytvoreno: datum(2026, 12, 10))
        let b = Ukol(text: "B", vytvoreno: datum(2026, 12, 12))
        denik.uloz(a)
        denik.uloz(b)
        denik.prepniSplneno(b, ted: datum(2026, 12, 13, 10, 0))
        XCTAssertEqual(denik.viditelne.map(\.text), ["A", "B"])
        XCTAssertEqual(denik.viditelne.last?.upraveno, datum(2026, 12, 13, 10, 0))
    }

    func testSmazaniNastaviPriznakAUkolSkryje() throws {
        let denik = novyDenik()
        let a = Ukol(text: "A", vytvoreno: datum(2026, 12, 10))
        denik.uloz(a)
        denik.smaz(a, ted: datum(2026, 12, 13, 10, 0))
        XCTAssertTrue(denik.viditelne.isEmpty)

        // Soubor zůstává s příznakem, aby se smazání mohlo přenést na další zařízení.
        let ulozene = try SouborovyUkolRepository(slozka: slozka).nactiVse()
        XCTAssertEqual(ulozene.first?.smazano, datum(2026, 12, 13, 10, 0))
    }

    func testDataPrezijiNoveSpusteni() {
        novyDenik().uloz(Ukol(text: "Trvalý", vytvoreno: datum(2026, 12, 13)))
        XCTAssertEqual(novyDenik().viditelne.map(\.text), ["Trvalý"])
    }
}

@MainActor
final class DenikRozvrhTests: XCTestCase {
    func testZmenaRozvrhuSeUloziAPrezijeSpusteni() throws {
        let slozka = FileManager.default.temporaryDirectory.appendingPathComponent("test-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: slozka) }

        let denik = Denik(uloziste: SouborovyUkolRepository(slozka: slozka))
        XCTAssertEqual(denik.rozvrh.hodiny.count, 6, "Bez souboru platí výchozí rozvrh")
        let matematika = Predmet.vychozi[1].id
        denik.zmenRozvrh(ted: datum(2026, 12, 13, 10, 0)) { $0.nastav(matematika, den: .po, hodina: 1) }

        let znovu = Denik(uloziste: SouborovyUkolRepository(slozka: slozka))
        XCTAssertEqual(znovu.rozvrh.predmetId(den: .po, hodina: 1), matematika)
        XCTAssertEqual(znovu.rozvrh.upraveno, datum(2026, 12, 13, 10, 0))
    }
}
