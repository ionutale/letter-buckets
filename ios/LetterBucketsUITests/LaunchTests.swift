import XCTest

final class LaunchTests: XCTestCase {
    func testHomeShowsBrandPlayAndSettings() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["Letter Buckets"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["home.play"].exists)
        XCTAssertTrue(app.buttons["home.settings"].exists)

        let window = app.windows.firstMatch
        XCTAssertTrue(window.exists)
        XCTAssertGreaterThan(window.frame.height, window.frame.width, "The home must be laid out in portrait.")
    }

    func testPlayAndSettingsOpenTheirScreens() {
        let app = XCUIApplication()
        app.launch()

        let play = app.buttons["home.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        play.tap()
        XCTAssertTrue(app.staticTexts["Level Map"].waitForExistence(timeout: 5))

        app.buttons["placeholder.back"].tap()
        let settings = app.buttons["home.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 5))
    }
}
