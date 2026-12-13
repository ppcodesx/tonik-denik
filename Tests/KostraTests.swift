import XCTest
@testable import TonikDenik

final class KostraTests: XCTestCase {
    func testZobrazovanyNazevAplikace() {
        let nazev = Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
        XCTAssertEqual(nazev, "Toníkův deník")
    }

    func testPopiskyOpravneniJsouVyplnene() {
        for klic in ["NSMicrophoneUsageDescription", "NSSpeechRecognitionUsageDescription"] {
            let text = Bundle.main.object(forInfoDictionaryKey: klic) as? String
            XCTAssertFalse((text ?? "").isEmpty, "Chybí \(klic)")
        }
    }
}
