import XCTest

/// Prochází obrazovky a ukládá snímky (artefakt `screenshots` v CI).
final class SnimkyUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testDenik() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uitest"]
        app.launch()
        XCTAssertTrue(app.staticTexts["denik.prazdny"].waitForExistence(timeout: 15))
        snimek("01-Denik", app: app)
    }

    @MainActor
    private func snimek(_ nazev: String, app: XCUIApplication) {
        let zarizeni = UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
        let priloha = XCTAttachment(screenshot: app.screenshot())
        priloha.name = "\(zarizeni)-\(nazev)"
        priloha.lifetime = .keepAlways
        add(priloha)
    }
}
