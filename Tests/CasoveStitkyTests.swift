import XCTest
@testable import Ukolnicek

final class CasoveStitkyTests: XCTestCase {
    let k = prazskyKalendar

    func testDatumCas() {
        XCTAssertEqual(CasoveStitky.datumCas(datum(2026, 12, 13, 16, 55), kalendar: k), "13. 12. 2026, 16:55")
        XCTAssertEqual(CasoveStitky.datumCas(datum(2026, 12, 9, 8, 5), kalendar: k), "9. 12. 2026, 8:05")
        XCTAssertEqual(CasoveStitky.datumCas(datum(2027, 1, 1, 0, 0), kalendar: k), "1. 1. 2027, 0:00")
    }

    func testTermin() {
        // Neděle 13. 12. 2026 večer.
        let ted = datum(2026, 12, 13, 21, 30)
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 13), ted: ted, kalendar: k), "na dnes")
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 14), ted: ted, kalendar: k), "do zítřka")
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 15), ted: ted, kalendar: k), "do pozítří")
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 16), ted: ted, kalendar: k), "do středy")
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 17), ted: ted, kalendar: k), "do čtvrtka")
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 18), ted: ted, kalendar: k), "do pátku")
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 19), ted: ted, kalendar: k), "do soboty")
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 20), ted: ted, kalendar: k), "do 20. 12.")
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 10), ted: ted, kalendar: k), "do 10. 12.")
        XCTAssertEqual(CasoveStitky.termin(datum(2027, 1, 5), ted: ted, kalendar: k), "do 5. 1. 2027")
    }

    func testTerminTesneKolemPulnoci() {
        let ted = datum(2026, 12, 13, 23, 59)
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 14, 0, 0), ted: ted, kalendar: k), "do zítřka")
        let poPulnoci = datum(2026, 12, 14, 0, 1)
        XCTAssertEqual(CasoveStitky.termin(datum(2026, 12, 14), ted: poPulnoci, kalendar: k), "na dnes")
    }

    func testTerminKratce() {
        let ted = datum(2026, 12, 13, 10, 0)
        XCTAssertEqual(CasoveStitky.terminKratce(datum(2026, 12, 13), ted: ted, kalendar: k), "dnes")
        XCTAssertEqual(CasoveStitky.terminKratce(datum(2026, 12, 14), ted: ted, kalendar: k), "zítra")
        XCTAssertEqual(CasoveStitky.terminKratce(datum(2026, 12, 18), ted: ted, kalendar: k), "pátek")
        XCTAssertEqual(CasoveStitky.terminKratce(datum(2026, 12, 24), ted: ted, kalendar: k), "24. 12.")
    }

    func testMeta() {
        let ted = datum(2026, 12, 13, 17, 0)
        var ukol = Ukol(text: "Test", vytvoreno: datum(2026, 12, 13, 16, 55))
        XCTAssertEqual(CasoveStitky.meta(ukol, ted: ted, kalendar: k), "Napsáno 13. 12. 2026, 16:55")

        ukol.termin = datum(2026, 12, 14)
        XCTAssertEqual(CasoveStitky.meta(ukol, ted: ted, kalendar: k), "Napsáno 13. 12. 2026, 16:55 · do zítřka")

        ukol.upravenText = datum(2026, 12, 13, 18, 2)
        XCTAssertEqual(
            CasoveStitky.meta(ukol, ted: ted, kalendar: k),
            "Napsáno 13. 12. 2026, 16:55 · Upraveno 13. 12. 2026, 18:02 · do zítřka"
        )
    }

    func testDenZa() {
        let ted = datum(2026, 12, 13, 16, 55)
        XCTAssertEqual(CasoveStitky.den(za: 0, od: ted, kalendar: k), datum(2026, 12, 13))
        XCTAssertEqual(CasoveStitky.den(za: 1, od: ted, kalendar: k), datum(2026, 12, 14))
        XCTAssertEqual(CasoveStitky.den(za: 19, od: ted, kalendar: k), datum(2027, 1, 1))
    }
}
