import XCTest

/// The UI in Italian, German and Russian. The five-language catalog is checked
/// key-by-key in `ResourceTests`; this smoke test proves the running app picks
/// the system language, renders Latin-ext and Cyrillic glyphs, and never shows
/// a raw catalog key.
final class LocalizationTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testTheHomeAndSettingsSpeakItalianGermanAndRussian() {
        assertLanguage(
            code: "it",
            locale: "it_IT",
            play: "Gioca",
            wordBook: "Libro delle parole",
            settings: "Impostazioni"
        )
        assertLanguage(
            code: "ro",
            locale: "ro_RO",
            play: "Joacă",
            wordBook: "Cartea cuvintelor",
            settings: "Setări"
        )
        assertLanguage(
            code: "de",
            locale: "de_DE",
            play: "Spielen",
            wordBook: "Wörterbuch",
            settings: "Einstellungen"
        )
        assertLanguage(
            code: "ru",
            locale: "ru_RU",
            play: "Играть",
            wordBook: "Книга слов",
            settings: "Настройки"
        )
    }

    private func assertLanguage(
        code: String,
        locale: String,
        play: String,
        wordBook: String,
        settings: String
    ) {
        let app = XCUIApplication()
        app.launchArguments = [
            "--ui-test",
            "-AppleLanguages", "(\(code))",
            "-AppleLocale", locale
        ]
        app.launch()

        let playButton = app.buttons["home.play"]
        XCTAssertTrue(
            playButton.waitForExistence(timeout: 10),
            "\(code): the home must render in the selected language."
        )
        XCTAssertTrue(
            playButton.label.contains(play),
            "\(code): Play should read “\(play)”, got “\(playButton.label)”."
        )
        XCTAssertTrue(
            app.buttons["home.words"].label.contains(wordBook),
            "\(code): the Word Book should read “\(wordBook)”, got “\(app.buttons["home.words"].label)”."
        )

        app.buttons["home.settings"].tap()
        XCTAssertTrue(
            app.buttons["settings.back"].waitForExistence(timeout: 5),
            "\(code): Settings must open."
        )
        XCTAssertTrue(
            app.staticTexts[settings].exists,
            "\(code): the Settings heading should read “\(settings)”."
        )
        XCTAssertFalse(
            app.staticTexts["word_book"].exists,
            "\(code): a raw catalog key reached the UI."
        )
        XCTAssertFalse(
            app.staticTexts["settings"].exists,
            "\(code): a raw catalog key reached the UI."
        )

        app.terminate()
    }
}
