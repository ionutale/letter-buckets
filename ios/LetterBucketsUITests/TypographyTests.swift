import XCTest

/// Dynamic Type and small-screen layout checks.
///
/// The letter tiles stay a stable size, so a word row never reflows away from
/// its slots. Labels scale, so the large accessibility sizes are the hard case
/// for the home, the map and the word panel. Run the 8-letter test on an
/// iPhone SE-class 320 pt simulator; the accessibility-size test runs on any
/// phone.
final class TypographyTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testCriticalControlsStayReachableAtAccessibilityTextSizes() {
        let app = XCUIApplication()
        app.launchArguments = [
            "--ui-test",
            "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        app.launch()

        let play = app.buttons["home.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        XCTAssertTrue(play.isHittable, "Play must stay reachable at accessibility sizes.")
        play.tap()

        XCTAssertTrue(
            app.buttons["map.back"].waitForExistence(timeout: 5),
            "The level map must open at accessibility sizes."
        )
        let levelOne = app.buttons["map.level.1"]
        XCTAssertTrue(levelOne.exists && levelOne.isHittable)
        levelOne.tap()

        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 5),
            "Level 1 must open at accessibility sizes."
        )
        let bucket = app.buttons["level.bucket.0"]
        XCTAssertTrue(bucket.exists && bucket.isHittable)
        bucket.tap()

        XCTAssertTrue(
            app.buttons["wordPanel.close"].waitForExistence(timeout: 5),
            "The word panel must open at accessibility sizes."
        )
        XCTAssertTrue(app.buttons["wordPanel.hear"].isHittable)
        XCTAssertTrue(app.buttons["wordPanel.hint"].isHittable)
    }

    /// Level 9's second word is SAUCEPAN: eight letters on a 320 pt screen.
    /// The row must fit inside the window, and the tray tiles stay large enough
    /// to drag or tap.
    func testAnEightLetterWordFitsA320PointScreen() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test", "--ui-test-long-word"]
        app.launch()

        XCTAssertTrue(
            app.buttons["level.bucket.1"].waitForExistence(timeout: 10),
            "The long-word fixture must open level 9."
        )
        XCTAssertEqual(app.staticTexts["level.theme"].label, "In the kitchen")

        let bucket = app.buttons["level.bucket.1"]
        XCTAssertTrue(bucket.isHittable)
        bucket.tap()

        XCTAssertTrue(
            app.buttons["wordPanel.close"].waitForExistence(timeout: 5),
            "Tapping the bucket must open the word panel."
        )

        let window = app.windows.firstMatch
        let row = app.descendants(matching: .any).matching(
            NSPredicate(
                format: "identifier BEGINSWITH 'wordPanel.word.' "
                    + "OR identifier BEGINSWITH 'wordPanel.slot.'"
            )
        )
        XCTAssertEqual(
            row.count,
            8,
            "SAUCEPAN must lay out eight letter positions."
        )
        for index in 0..<row.count {
            let element = row.element(boundBy: index)
            XCTAssertGreaterThanOrEqual(
                element.frame.minX,
                window.frame.minX - 0.5,
                "Letter position \(index) starts outside the screen."
            )
            XCTAssertLessThanOrEqual(
                element.frame.maxX,
                window.frame.maxX + 0.5,
                "Letter position \(index) runs past the right edge."
            )
        }

        let tiles = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'wordPanel.tile.'")
        )
        XCTAssertGreaterThanOrEqual(
            tiles.count,
            1,
            "SAUCEPAN needs tray tiles for its gaps."
        )
        for index in 0..<tiles.count {
            let tile = tiles.element(boundBy: index)
            XCTAssertGreaterThanOrEqual(
                tile.frame.height,
                43.5,
                "Tray tile \(index) is below the 44 pt target."
            )
            XCTAssertGreaterThanOrEqual(
                tile.frame.width,
                43.5,
                "Tray tile \(index) is below the 44 pt target."
            )
        }
    }
}
