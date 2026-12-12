import XCTest

/// The first visible app slice: the paper cover, the world switcher, the shelf
/// and the two routes a child can reach from home.
///
/// `--ui-test` runs the app with a deterministic English save (level 1, world 1
/// active) and a pack client that never touches the network, so the assertions
/// do not depend on whatever progress is already on the simulator.
final class HomeFlowTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchCleanApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test"]
        app.launch()
        return app
    }

    func testHomeShowsTheCoverWorldSwitcherAndShelf() {
        let app = launchCleanApp()

        XCTAssertTrue(
            app.staticTexts["Letter Buckets"].waitForExistence(timeout: 10),
            "The brand must be the first thing the home shows."
        )

        let play = app.buttons["home.play"]
        XCTAssertTrue(play.exists, "The Play button is missing.")
        XCTAssertTrue(play.label.contains("Level 1"), "Play must show the current level: \(play.label)")
        XCTAssertTrue(play.label.contains("Pets"), "Play must show the current theme: \(play.label)")

        let world1 = app.buttons["home.world.p1"]
        let world2 = app.buttons["home.world.p2"]
        let world3 = app.buttons["home.world.p3"]
        XCTAssertTrue(world1.exists, "World 1 is missing.")
        XCTAssertTrue(world2.exists, "World 2 is missing.")
        XCTAssertTrue(world3.exists, "World 3 is missing.")
        XCTAssertFalse(world1.label.contains("Locked"), "World 1 is always open: \(world1.label)")
        XCTAssertTrue(world2.label.contains("Locked"), "A clean save leaves world 2 locked: \(world2.label)")
        XCTAssertTrue(world3.label.contains("Locked"), "A clean save leaves world 3 locked: \(world3.label)")

        for identifier in ["home.levels", "home.words", "home.album", "home.progress"] {
            XCTAssertTrue(app.buttons[identifier].exists, "Missing shelf destination \(identifier).")
        }

        XCTAssertTrue(app.buttons["home.language"].exists, "The language shortcut is missing.")
        XCTAssertTrue(app.buttons["home.settings"].exists, "The settings shortcut is missing.")
        XCTAssertTrue(app.staticTexts["Chapter 1"].exists, "The chapter line is missing.")
        XCTAssertTrue(app.staticTexts["Easy"].exists, "The mode chip is missing.")
        XCTAssertFalse(
            app.otherElements["home.download"].exists,
            "The download card must stay hidden on a clean save with no download running."
        )
    }

    func testPlayOpensTheLevelMapAndSettingsOpensSettings() {
        let app = launchCleanApp()

        let play = app.buttons["home.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        play.tap()
        XCTAssertTrue(
            app.staticTexts["Level Map"].waitForExistence(timeout: 5),
            "Play must open the level map placeholder."
        )

        app.buttons["placeholder.back"].tap()
        let settings = app.buttons["home.settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5))
        settings.tap()
        XCTAssertTrue(
            app.staticTexts["Settings"].waitForExistence(timeout: 5),
            "Settings must open its placeholder screen."
        )
    }

    /// Task 13's level-50 “next world” action asks for a world from a level
    /// screen. The preparation card is owned by the root, so it must cover any
    /// route, not only the home.
    func testPreparationCardIsVisibleOverANonHomeRoute() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test", "--ui-test-unready-world"]
        app.launch()

        XCTAssertTrue(
            app.staticTexts["Level Map"].waitForExistence(timeout: 10),
            "The fixture opens the level map before asking for unready world 2."
        )
        XCTAssertTrue(
            app.buttons["home.download.retry"].waitForExistence(timeout: 5),
            "The preparation card must be visible over a non-home route."
        )
        XCTAssertTrue(app.staticTexts["World 2"].exists)
        XCTAssertTrue(app.buttons["home.download.all"].exists)

        app.buttons["home.download.close"].tap()
        XCTAssertTrue(
            app.staticTexts["Level Map"].waitForExistence(timeout: 5),
            "Closing the card returns to the route underneath it."
        )
        XCTAssertFalse(app.buttons["home.download.retry"].exists)
    }
}
