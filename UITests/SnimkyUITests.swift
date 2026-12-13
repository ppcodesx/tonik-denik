import XCTest

/// Prochází obrazovky a ukládá snímky (artefakt `screenshots` v CI).
final class SnimkyUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testObrazovky() throws {
        let app = XCUIApplication()
        // Středa 16. 12. 2026 v 10:00 pražského času: právě běží 3. hodina (Český jazyk).
        app.launchArguments += ["-uitest", "-uitest-cas", "2026-12-16T09:00:00Z"]
        app.launchEnvironment["TZ"] = "Europe/Prague"
        app.launch()

        XCTAssertTrue(prvek(obsahujici: "Pracovní sešit, strana 42", v: app).waitForExistence(timeout: 20))
        snimek("01-Denik", app: app)

        // Nový úkol: psaní.
        app.buttons["denik.novy"].tap()
        let pole = app.textViews["editor.text"]
        XCTAssertTrue(pole.waitForExistence(timeout: 5))
        pole.tap()
        pole.typeText("Naučit se slovíčka z lekce 3")
        XCTAssertTrue(prvek(obsahujici: "Napsáno 16. 12. 2026", v: app).waitForExistence(timeout: 5))
        snimek("02-NovyUkol", app: app)

        // Výběr předmětu: nahoře návrh podle rozvrhu.
        app.buttons["editor.predmet"].tap()
        XCTAssertTrue(prvek(obsahujici: "právě teď, 3. hodina", v: app).waitForExistence(timeout: 5))
        XCTAssertTrue(prvek(obsahujici: "Český jazyk, právě teď", v: app).exists)
        snimek("03-VyberPredmetu", app: app)
        app.buttons["Angličtina"].tap()

        // Termín se předvyplní na příští hodinu angličtiny (pátek 18. 12. = pozítří).
        XCTAssertTrue(prvek(obsahujici: "Na kdy: pozítří", v: app).waitForExistence(timeout: 5))
        snimek("04-NovyUkolVyplneny", app: app)

        // Uložení a návrat do seznamu.
        app.buttons["editor.ulozit"].tap()
        XCTAssertTrue(prvek(obsahujici: "Naučit se slovíčka z lekce 3", v: app).waitForExistence(timeout: 5))
        XCTAssertTrue(prvek(obsahujici: "do pozítří", v: app).exists)
        snimek("05-DenikSNovymUkolem", app: app)

        // Rozvrh.
        app.buttons["denik.rozvrh"].tap()
        XCTAssertTrue(app.navigationBars["Rozvrh"].waitForExistence(timeout: 5))
        XCTAssertTrue(prvek(obsahujici: "Právě probíhá 3. hodina: Český jazyk", v: app).waitForExistence(timeout: 5))
        snimek("06-Rozvrh", app: app)

        // Editor rozvrhu.
        app.buttons["rozvrh.upravit"].tap()
        XCTAssertTrue(app.navigationBars["Upravit rozvrh"].waitForExistence(timeout: 5))
        snimek("07-EditorRozvrhu", app: app)

        // Úprava jedné hodiny: předmět a čas od do.
        app.buttons["editor.hodina.1"].tap()
        XCTAssertTrue(app.navigationBars["1. hodina, středa"].waitForExistence(timeout: 5))
        snimek("08-UpravaHodiny", app: app)
        app.navigationBars["1. hodina, středa"].buttons["Zrušit"].tap()
        XCTAssertTrue(app.navigationBars["Upravit rozvrh"].waitForExistence(timeout: 5))
        app.navigationBars["Upravit rozvrh"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.navigationBars["Rozvrh"].waitForExistence(timeout: 5))
        if UIDevice.current.userInterfaceIdiom != .pad {
            // Na iPadu je seznam pořád vidět vlevo, zpět není potřeba.
            app.navigationBars["Rozvrh"].buttons.element(boundBy: 0).tap()
        }

        // Nastavení.
        XCTAssertTrue(app.buttons["denik.nastaveni"].waitForExistence(timeout: 5))
        app.buttons["denik.nastaveni"].tap()
        XCTAssertTrue(app.navigationBars["Nastavení"].waitForExistence(timeout: 5))
        snimek("09-Nastaveni", app: app)
    }

    /// Úvodní výběr složky a nabídka rozepsaného úkolu z jiného zařízení.
    @MainActor
    func testUvodAKoncept() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-uitest", "-uitest-uvod", "-uitest-koncept", "-uitest-cas", "2026-12-16T09:00:00Z"]
        app.launchEnvironment["TZ"] = "Europe/Prague"
        app.launch()

        let jenZarizeni = app.buttons["Zatím jen v tomto zařízení"]
        XCTAssertTrue(jenZarizeni.waitForExistence(timeout: 20))
        snimek("00-UvodSlozka", app: app)
        jenZarizeni.tap()

        XCTAssertTrue(app.buttons["denik.novy"].waitForExistence(timeout: 5))
        app.buttons["denik.novy"].tap()
        let pokracovat = app.buttons["editor.pokracovat"]
        XCTAssertTrue(pokracovat.waitForExistence(timeout: 5))
        snimek("02b-NabidkaKonceptu", app: app)
        pokracovat.tap()
        let pole = app.textViews["editor.text"]
        let vyplneno = NSPredicate(format: "value CONTAINS %@", "Přinést kartičky se slovíčky")
        expectation(for: vyplneno, evaluatedWith: pole)
        waitForExpectations(timeout: 5)
        XCTAssertFalse(pokracovat.exists, "Nabídka po převzetí zmizí")
        XCTAssertTrue(prvek(obsahujici: "Angličtina", v: app).waitForExistence(timeout: 5))
        snimek("02c-KonceptPrevzaty", app: app)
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
