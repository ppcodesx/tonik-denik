import XCTest
@testable import Ukolnicek

final class DiktovaniTests: XCTestCase {
    func testSpojeniTextu() {
        XCTAssertEqual(Diktovani.spoj(zaklad: "", prepis: "Naučit se slovíčka"), "Naučit se slovíčka")
        XCTAssertEqual(Diktovani.spoj(zaklad: "Naučit se slovíčka", prepis: "a procvičit výslovnost"),
                       "Naučit se slovíčka a procvičit výslovnost")
        XCTAssertEqual(Diktovani.spoj(zaklad: "Úkol: ", prepis: "strana 42"), "Úkol: strana 42")
        XCTAssertEqual(Diktovani.spoj(zaklad: "První řádek\n", prepis: "druhý"), "První řádek\ndruhý")
        XCTAssertEqual(Diktovani.spoj(zaklad: "Beze změny", prepis: ""), "Beze změny")
    }

    func testPopiskyOpravneniJsouCesky() {
        for klic in ["NSMicrophoneUsageDescription", "NSSpeechRecognitionUsageDescription"] {
            let text = Bundle.main.object(forInfoDictionaryKey: klic) as? String ?? ""
            XCTAssertTrue(text.contains("ř") || text.contains("í") || text.contains("á"), "\(klic) má být česky: \(text)")
        }
    }

    @MainActor
    func testHlaskyVedouDoNastaveni() {
        XCTAssertTrue(Diktovani.Problem.mikrofonZakazan.vedeDoNastaveni)
        XCTAssertTrue(Diktovani.Problem.rozpoznavaniZakazano.vedeDoNastaveni)
        XCTAssertFalse(Diktovani.Problem.nedostupne.vedeDoNastaveni)
        XCTAssertTrue(Diktovani.Problem.mikrofonZakazan.zprava.contains("Nastavení"))
    }
}
