import XCTest

/// Dynamic Type and small-screen layout checks.
///
/// The letter tiles stay a stable size, so a word row never reflows away from
/// its slots. Labels scale, so the large accessibility sizes are the hard case
/// for the home, the map, the word panel and the completion badges. Run the
/// 8-letter test on an iPhone SE-class 320 pt simulator; the accessibility-size
/// test runs on any phone.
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
    /// to drag or tap. The inline gaps are ~32.5 pt on the narrowest phone;
    /// that is the recorded trade-off (8 × 44 pt cannot fit 320 pt), while the
    /// tray remains the 44 pt target. On a phone wide enough that the inline
    /// gaps exceed 44 pt, the narrow-phone cap does not apply.
    func testAnEightLetterWordFitsA320PointScreen() {
        let app = XCUIApplication()
        // R77: no idle hint chain, so no pulse (`scaleEffect(0.97)`) or
        // auto-placement can change a slot's frame between measurements.
        app.launchArguments = ["--ui-test", "--ui-test-no-hints", "--ui-test-long-word"]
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

        // The accepted small-phone trade-off: 8 × 44 pt + 7 × 4 pt spacing
        // cannot fit 320 pt. The tray below stays the 44 pt target. Record the
        // real inline size on this device instead of pretending every gap is
        // 44 pt; WordRowLayoutTests pins the 320 pt value at 32.5 pt.
        var inlineGapWidths: [CGFloat] = []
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
            if element.identifier.hasPrefix("wordPanel.slot.") {
                inlineGapWidths.append(element.frame.width)
                // R76: 8 inline gaps first exceed 44 pt at 413 pt
                // ((413 − 32 − 7×4) / 8 = 44.125). At 412 pt they are exactly
                // 44 pt, so the narrow-phone cap applies up to and including
                // 412, not 430.
                if window.frame.width <= 412 {
                    XCTAssertLessThanOrEqual(
                        element.frame.width,
                        44,
                        "A narrow-phone 8-letter inline gap stays below 44 pt."
                    )
                }
                XCTAssertGreaterThan(
                    element.frame.width,
                    30,
                    "The inline gap must stay large enough for a deliberate tap."
                )
            }
        }
        XCTAssertGreaterThan(inlineGapWidths.count, 0, "SAUCEPAN must have at least one inline gap.")

        if let recordedWidth = inlineGapWidths.first {
            let attachment = XCTAttachment(
                string: "Inline gap width on a \(Int(window.frame.width)) pt screen: \(recordedWidth) pt"
            )
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        for width in inlineGapWidths.dropFirst() {
            XCTAssertEqual(
                width,
                inlineGapWidths[0],
                accuracy: 0.5,
                "Every inline gap in the row must be the same size."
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

    // MARK: - Completion badges

    /// The four chapter badges share one row at the default text size. The
    /// screenshot set depends on that shape, so it is pinned here.
    func testTheFourChapterBadgesStayOnOneRowAtDefaultTextSize() {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test", "--ui-test-screenshot-complete"]
        app.launch()

        XCTAssertTrue(
            element(app, "complete").waitForExistence(timeout: 10),
            "The completion fixture must present the card."
        )
        let badges = badgeElements(app)
        XCTAssertEqual(badges.count, 4, "The chapter-ten card shows four badges.")

        let window = app.windows.firstMatch
        let frames = badgeFrames(badges)
        for (index, frame) in frames.enumerated() {
            XCTAssertGreaterThanOrEqual(frame.minX, window.frame.minX - 0.5)
            XCTAssertLessThanOrEqual(
                frame.maxX,
                window.frame.maxX + 0.5,
                "Default-size badge \(index) must stay inside the screen."
            )
        }

        for index in 1..<frames.count {
            XCTAssertGreaterThanOrEqual(
                frames[index].minX,
                frames[index - 1].maxX - 1,
                "Default-size badges must sit side by side, not wrap."
            )
        }
        XCTAssertLessThanOrEqual(
            frames.map(\.maxY).max()! - frames.map(\.minY).min()!,
            64,
            "The four badges must stay in one visual band at the default size."
        )
    }

    /// At accessibility sizes the labels can no longer share a row. The row must
    /// wrap into separate rows without clipping and without losing a badge.
    func testTheFourChapterBadgesWrapWithoutClippingAtAccessibilitySizes() {
        let app = XCUIApplication()
        app.launchArguments = [
            "--ui-test",
            "--ui-test-screenshot-complete",
            "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityXXXL"
        ]
        app.launch()

        XCTAssertTrue(
            element(app, "complete").waitForExistence(timeout: 10),
            "The completion card must render at accessibility sizes."
        )
        let badges = badgeElements(app)
        XCTAssertEqual(badges.count, 4, "Wrapping must keep every badge.")

        let window = app.windows.firstMatch
        let frames = badgeFrames(badges)
        for (index, frame) in frames.enumerated() {
            XCTAssertGreaterThan(frame.width, 0)
            XCTAssertGreaterThanOrEqual(
                frame.minX,
                window.frame.minX - 0.5,
                "Accessibility badge \(index) starts outside the screen."
            )
            XCTAssertLessThanOrEqual(
                frame.maxX,
                window.frame.maxX + 0.5,
                "Accessibility badge \(index) is clipped at the right edge."
            )
        }
        XCTAssertGreaterThanOrEqual(
            Set(frames.map { Int($0.minY.rounded()) }).count,
            2,
            "Accessibility sizes must wrap the badges onto more than one row."
        )
    }

    // MARK: - Badge helpers

    private func badgeElements(_ app: XCUIApplication) -> [XCUIElement] {
        let query = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'complete.badge.'")
        )
        return (0..<query.count).map { query.element(boundBy: $0) }
    }

    private func badgeFrames(_ badges: [XCUIElement]) -> [CGRect] {
        badges.map(\.frame).sorted { $0.minX < $1.minX }
    }

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}
