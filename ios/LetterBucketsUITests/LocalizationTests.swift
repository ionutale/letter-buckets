import XCTest

/// The in-app language picker is the UI language control: choosing a language
/// in Settings must relabel the running app, not only swap content and
/// progress. The five-language catalog is checked key-by-key in `ResourceTests`;
/// this test proves the runtime switch and the Latin-ext/Cyrillic glyphs.
final class LocalizationTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testChoosingALanguageSwitchesTheChromeWithoutRelaunching() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test"]
        app.launch()

        openSettings(app)
        XCTAssertEqual(element(app, "settings.title").label, "Settings")

        assertLanguage(
            app,
            code: "it",
            settings: "Impostazioni",
            play: "Gioca",
            wordBook: "Libro delle parole"
        )
        assertLanguage(
            app,
            code: "ro",
            settings: "Setări",
            play: "Joacă",
            wordBook: "Cartea cuvintelor"
        )
        assertLanguage(
            app,
            code: "de",
            settings: "Einstellungen",
            play: "Spielen",
            wordBook: "Wörterbuch"
        )
        assertLanguage(
            app,
            code: "ru",
            settings: "Настройки",
            play: "Играть",
            wordBook: "Книга слов"
        )

        // Leave the deterministic UI-test save in English for any later test
        // that reuses the suite.
        app.buttons["settings.language.en"].tap()
        XCTAssertEqual(
            waitForLabel(element(app, "settings.title"), "Settings", timeout: 5),
            .completed,
            "Switching back to English must restore the English chrome."
        )
    }

    private func assertLanguage(
        _ app: XCUIApplication,
        code: String,
        settings: String,
        play: String,
        wordBook: String
    ) {
        let row = app.buttons["settings.language.\(code)"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "\(code): the language row is missing.")
        row.tap()

        XCTAssertEqual(
            waitForLabel(element(app, "settings.title"), settings, timeout: 5),
            .completed,
            "\(code): the Settings chrome must change immediately."
        )
        XCTAssertFalse(
            app.staticTexts["settings"].exists,
            "\(code): a raw catalog key reached the UI."
        )

        app.buttons["settings.back"].tap()
        let playButton = app.buttons["home.play"]
        XCTAssertTrue(
            playButton.waitForExistence(timeout: 5),
            "\(code): the home must still be on screen."
        )
        XCTAssertTrue(
            playButton.label.contains(play),
            "\(code): Play should read “\(play)”, got “\(playButton.label)”."
        )
        XCTAssertTrue(
            app.buttons["home.words"].label.contains(wordBook),
            "\(code): the Word Book should read “\(wordBook)”, got “\(app.buttons["home.words"].label)”."
        )
        XCTAssertFalse(
            app.staticTexts["word_book"].exists,
            "\(code): a raw catalog key reached the UI."
        )

        openSettings(app)
    }

    private func openSettings(_ app: XCUIApplication) {
        let settings = app.buttons["home.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 10), "The settings shortcut is missing.")
        settings.tap()
        XCTAssertTrue(
            app.buttons["settings.back"].waitForExistence(timeout: 10),
            "Settings must open."
        )
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func waitForLabel(
        _ element: XCUIElement,
        _ label: String,
        timeout: TimeInterval
    ) -> XCTWaiter.Result {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", label),
            object: element
        )
        return XCTWaiter().wait(for: [expectation], timeout: timeout)
    }
}
