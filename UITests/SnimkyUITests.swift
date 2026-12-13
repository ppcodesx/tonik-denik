import XCTest

/// Prochází obrazovky a ukládá snímky (artefakt `screenshots` v CI).
final class SnimkyUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testObrazovky() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uitest"]
        app.launch()

        XCTAssertTrue(prvek(obsahujici: "Pracovní sešit, strana 42", v: app).waitForExistence(timeout: 20))
        snimek("01-Denik", app: app)

        // Nový úkol: psaní.
        app.buttons["denik.novy"].tap()
        let pole = app.textViews["editor.text"]
        XCTAssertTrue(pole.waitForExistence(timeout: 5))
        pole.tap()
        pole.typeText("Naučit se slovíčka z lekce 3")
        XCTAssertTrue(prvek(obsahujici: "Napsáno", v: app).waitForExistence(timeout: 5))
        snimek("02-NovyUkol", app: app)

        // Výběr předmětu.
        app.buttons["editor.predmet"].tap()
        let anglictina = app.buttons["Angličtina"]
        XCTAssertTrue(anglictina.waitForExistence(timeout: 5))
        snimek("03-VyberPredmetu", app: app)
        anglictina.tap()

        // Termín.
        app.buttons["editor.nakdy"].tap()
        let zitra = app.buttons["Zítra"]
        XCTAssertTrue(zitra.waitForExistence(timeout: 5))
        zitra.tap()
        snimek("04-NovyUkolVyplneny", app: app)

        // Uložení a návrat do seznamu.
        app.buttons["editor.ulozit"].tap()
        XCTAssertTrue(prvek(obsahujici: "Naučit se slovíčka z lekce 3", v: app).waitForExistence(timeout: 5))
        XCTAssertTrue(prvek(obsahujici: "do zítřka", v: app).exists)
        snimek("05-DenikSNovymUkolem", app: app)

        // Rozvrh.
        app.buttons["denik.rozvrh"].tap()
        XCTAssertTrue(app.navigationBars["Rozvrh"].waitForExistence(timeout: 5))
        snimek("06-Rozvrh", app: app)
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // Nastavení.
        XCTAssertTrue(app.buttons["denik.nastaveni"].waitForExistence(timeout: 5))
        app.buttons["denik.nastaveni"].tap()
        XCTAssertTrue(app.navigationBars["Nastavení"].waitForExistence(timeout: 5))
        snimek("07-Nastaveni", app: app)
    }

    @MainActor
    private func prvek(obsahujici text: String, v app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", text))
            .firstMatch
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
