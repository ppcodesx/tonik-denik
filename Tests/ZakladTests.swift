import XCTest
@testable import Ukolnicek

final class ZakladTests: XCTestCase {
    func testZobrazovanyNazevAplikace() {
        let nazev = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        XCTAssertEqual(nazev, "Úkolníček")
    }

    func testPopiskyOpravneniJsouVyplnene() {
        for klic in ["NSMicrophoneUsageDescription", "NSSpeechRecognitionUsageDescription"] {
            let text = Bundle.main.object(forInfoDictionaryKey: klic) as? String
            XCTAssertFalse((text ?? "").isEmpty, "Chybí \(klic)")
        }
    }

    func testVychoziPredmetyMajiUnikatniId() {
        let id = Set(Predmet.vychozi.map(\.id))
        XCTAssertEqual(id.count, Predmet.vychozi.count)
    }
}
