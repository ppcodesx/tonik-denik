import XCTest
@testable import Ukolnicek

final class RozvrhCSVTests: XCTestCase {
    func testPlatnySoubor() {
        let v = RozvrhCSV.nacti(text: "den;hodina;predmet\nPo;1;Český jazyk\nÚt;2;Matematika\nct;3;Angličtina\n")
        XCTAssertEqual(v.chyby, [])
        XCTAssertTrue(v.jeBezChyb)
        XCTAssertEqual(v.radky.map(\.den), [.po, .ut, .ct])
        XCTAssertEqual(v.radky.map(\.hodina), [1, 2, 3])
        XCTAssertEqual(v.radky.map(\.predmet), ["Český jazyk", "Matematika", "Angličtina"])
        XCTAssertEqual(v.radky.map(\.cisloRadku), [2, 3, 4])
    }

    func testBOMWindowsKonceRadkuADiakritikaVHlavicce() {
        let v = RozvrhCSV.nacti(text: "\u{FEFF}Den;Hodina;Předmět\r\nPá;1;Výtvarná výchova\r\n\r\nPa;2;Tělocvik\r\n")
        XCTAssertEqual(v.chyby, [])
        XCTAssertEqual(v.radky.map(\.den), [.pa, .pa])
        XCTAssertEqual(v.radky.map(\.cisloRadku), [2, 4])
    }

    func testUTF8Data() {
        let v = RozvrhCSV.nacti(data: Data("den;hodina;predmet\nČt;1;Hudební výchova".utf8))
        XCTAssertEqual(v.radky.first?.predmet, "Hudební výchova")
        let spatne = RozvrhCSV.nacti(data: Data([0x64, 0xFF, 0xFE, 0x00, 0xC3]))
        XCTAssertFalse(spatne.jeBezChyb)
    }

    func testChybejiciHlavicka() {
        let v = RozvrhCSV.nacti(text: "Po;1;Matematika\n")
        XCTAssertEqual(v.chyby.map(\.cisloRadku), [1])
        XCTAssertTrue(v.radky.isEmpty)
    }

    func testChybySCislyRadku() {
        let text = """
        den;hodina;predmet
        Xx;1;Matematika
        Po;abc;Matematika
        Po;0;Matematika
        Po;1;
        Po;1;Matematika
        po;1;Český jazyk
        Po;2
        Út;13;Matematika
        """
        let v = RozvrhCSV.nacti(text: text)
        XCTAssertEqual(v.chyby.map(\.cisloRadku), [2, 3, 4, 5, 7, 8, 9])
        XCTAssertTrue(v.chyby[4].popis.contains("řádku 6"), v.chyby[4].popis)
        XCTAssertEqual(v.radky.map(\.cisloRadku), [6])
        XCTAssertFalse(v.jeBezChyb)
    }

    func testPrazdnySoubor() {
        XCTAssertFalse(RozvrhCSV.nacti(text: "").jeBezChyb)
        XCTAssertFalse(RozvrhCSV.nacti(text: "den;hodina;predmet\n").jeBezChyb)
    }

    func testPouzitiNahradiRozvrhAPridaPredmety() {
        var r = Rozvrh.vychozi()
        r.nastav(Predmet.vychozi[4].id, den: .pa, hodina: 5)
        let v = RozvrhCSV.nacti(text: "den;hodina;predmet\nPo;1;matematika\nPo;7;Informatika\nÚt;1;Informatika\n")
        XCTAssertEqual(RozvrhCSV.novePredmety(v, v: r), ["Informatika"])

        RozvrhCSV.pouzij(v, na: &r)
        XCTAssertNil(r.predmetId(den: .pa, hodina: 5), "Starý rozvrh je nahrazen")
        XCTAssertEqual(r.predmetId(den: .po, hodina: 1), Predmet.vychozi[1].id, "Existující předmět bez ohledu na velikost písmen")
        let informatika = r.predmet(nazev: "Informatika")
        XCTAssertNotNil(informatika)
        XCTAssertEqual(informatika?.zkratka, "Inf")
        XCTAssertEqual(r.predmetId(den: .po, hodina: 7), informatika?.id)
        XCTAssertEqual(r.predmetId(den: .ut, hodina: 1), informatika?.id)
        XCTAssertEqual(r.hodiny.count, 7, "Hodiny se doplní")
        XCTAssertEqual(r.predmety.count, Predmet.vychozi.count + 1)
    }
}
