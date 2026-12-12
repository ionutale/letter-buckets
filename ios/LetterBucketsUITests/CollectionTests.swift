import XCTest

/// The three collection screens: the Word Book, the sticker album and the
/// grown-ups progress view.
///
/// `--ui-test-collected` seeds a deterministic English save with the first
/// twelve levels finished (36 words, 12 stickers), one word solved with a
/// mistake, and one correct placement recorded for every word. That gives every
/// screen fixed numbers to assert without playing twelve levels by hand:
/// 36 of 150 words, 12 of 50 stickers, 36 words completed, 35 first try, 1 with
/// a mistake and 97% accuracy.
final class CollectionTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Word Book

    func testWordBookShowsTheCountLockedChipsAndSpeaksAWord() {
        let app = launch(["--ui-test-collected"])
        openShelf(app, "home.words")

        let count = element(app, "wordBook.count")
        XCTAssertTrue(
            count.waitForExistence(timeout: 10),
            "The Word Book must show its per-world word count."
        )
        XCTAssertEqual(
            count.label,
            "36 of 150 words",
            "The count follows the active world and language, not the whole app."
        )

        // Level 1 is finished: all three chips are unlocked speaker buttons.
        for index in 0..<3 {
            let chip = app.buttons["wordBook.word.1.\(index)"]
            XCTAssertTrue(chip.exists, "Finished level 1 must unlock chip \(index).")
        }
        XCTAssertEqual(
            app.buttons["wordBook.word.1.0"].label,
            "Hear CAT",
            "An unlocked chip names the word and offers its speaker."
        )

        // Level 13 is past the cleared frontier: all three chips stay locked.
        for index in 0..<3 {
            let locked = element(app, "wordBook.locked.13.\(index)")
            XCTAssertTrue(
                locked.exists,
                "Level 13 must keep chip \(index) locked behind its question mark."
            )
            XCTAssertEqual(locked.label, "Word locked, level 13")
        }
        XCTAssertFalse(
            app.buttons["wordBook.word.13.0"].exists,
            "A locked word must never expose its text."
        )

        // Tapping an unlocked chip plays its clip and keeps the book open.
        app.buttons["wordBook.word.1.0"].tap()
        XCTAssertTrue(
            app.staticTexts["Word Book"].waitForExistence(timeout: 3),
            "Playing a word must not leave the Word Book."
        )
    }

    // MARK: - Album

    func testAlbumShowsFiftySlotsBadgesAndOpensAFilledSticker() {
        let app = launch(["--ui-test-collected"])
        openShelf(app, "home.album")

        let count = element(app, "album.count")
        XCTAssertTrue(
            count.waitForExistence(timeout: 10),
            "The album must show its per-world sticker count."
        )
        XCTAssertEqual(count.label, "12 of 50 stickers")

        // R53: the album opens at the child's current chapter. The collected
        // fixture has cleared twelve levels, so the current level is 13 and the
        // current chapter is 2. The pager seeds and scrolls on appear; give
        // that layout a moment.
        let currentDot = app.buttons["album.dot.2"]
        let currentChapter = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value == 'Current'"),
            object: currentDot
        )
        XCTAssertEqual(
            XCTWaiter().wait(for: [currentChapter], timeout: 5),
            .completed,
            "The album must open at the current chapter, not always chapter 1."
        )
        XCTAssertTrue(
            waitUntilHittable(app.buttons["album.slot.11"]),
            "The pager must scroll to the current chapter's spread."
        )

        // Five spreads of ten slots: twelve filled, thirty-eight empty.
        let slots = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH 'album.slot.'")
        )
        XCTAssertEqual(
            slots.count,
            50,
            "The album always lays out all fifty sticker slots."
        )
        XCTAssertEqual(
            element(app, "album.slot.13").label,
            "Level 13, empty",
            "An empty slot names its level instead of showing art."
        )

        // Four chapter badges on every spread.
        for badge in ["star", "firsttry", "nohints", "helpfree"] {
            XCTAssertTrue(
                badgeRow(app, chapter: 1, badge: badge).exists,
                "Chapter 1 must have a \(badge) badge row."
            )
        }

        for chapter in 1...5 {
            XCTAssertTrue(
                app.buttons["album.dot.\(chapter)"].exists,
                "The dot pager needs a dot for chapter \(chapter)."
            )
        }

        // A filled sticker is the level's shortcut. The pager starts on the
        // current chapter; jump to chapter 2 and back before opening a level.
        app.buttons["album.dot.2"].tap()
        XCTAssertTrue(
            waitUntilHittable(app.buttons["album.slot.11"]),
            "The dot pager must reach the second spread."
        )

        app.buttons["album.dot.1"].tap()
        let sticker = app.buttons["album.slot.1"]
        XCTAssertTrue(
            waitUntilHittable(sticker),
            "The first spread's sticker must be reachable after the dot jump."
        )
        sticker.tap()

        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 5),
            "A filled sticker must open its level."
        )
        XCTAssertEqual(app.staticTexts["level.theme"].label, "Pets")
    }

    // MARK: - Progress

    func testProgressShowsTheSummaryCardsAndChapters() {
        let app = launch(["--ui-test-collected"])
        openShelf(app, "home.progress")

        let words = element(app, "progress.words")
        XCTAssertTrue(
            words.waitForExistence(timeout: 10),
            "The progress view must show its summary cards."
        )
        XCTAssertEqual(words.label, "Words completed, 36")
        XCTAssertEqual(element(app, "progress.firstTry").label, "First try, 35")
        XCTAssertEqual(element(app, "progress.mistakes").label, "With mistakes, 1")
        XCTAssertEqual(element(app, "progress.accuracy").label, "Accuracy, 97%")
        XCTAssertEqual(element(app, "progress.correctLetters").label, "Correct letters, 36")
        XCTAssertEqual(element(app, "progress.wrongLetters").label, "Wrong letters, 1")

        for chapter in 1...5 {
            XCTAssertTrue(
                element(app, "progress.chapter.\(chapter)").exists,
                "Every chapter needs its own card."
            )
        }
        XCTAssertEqual(element(app, "progress.chapter.1.accuracy").label, "100%")
        XCTAssertEqual(element(app, "progress.chapter.2.accuracy").label, "86%")
    }

    /// A fresh save has nothing to count: the progress view shows its empty
    /// state and no summary cards.
    func testProgressShowsTheEmptyStateOnACleanSave() {
        let app = launch([])
        openShelf(app, "home.progress")

        XCTAssertTrue(
            element(app, "progress.empty").waitForExistence(timeout: 10),
            "A fresh save must show the “No words completed yet.” empty state."
        )
        XCTAssertFalse(
            element(app, "progress.words").exists,
            "The empty state must not show zero-valued summary cards."
        )
    }

    // MARK: - Navigation helpers

    private func launch(_ extraArguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["--ui-test"] + extraArguments
        app.launch()
        return app
    }

    private func openShelf(_ app: XCUIApplication, _ identifier: String) {
        let button = app.buttons[identifier]
        XCTAssertTrue(
            button.waitForExistence(timeout: 10),
            "Missing shelf destination \(identifier)."
        )
        button.tap()
    }

    // MARK: - Element helpers

    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// A badge row's identifier also carries its earned state, so tests match
    /// the row without pinning the state unless they assert it.
    private func badgeRow(
        _ app: XCUIApplication,
        chapter: Int,
        badge: String
    ) -> XCUIElement {
        app.descendants(matching: .any).matching(
            NSPredicate(
                format: "identifier BEGINSWITH %@",
                "album.badge.\(chapter).\(badge)."
            )
        ).firstMatch
    }

    private func waitUntilHittable(
        _ element: XCUIElement,
        timeout: TimeInterval = 5
    ) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isHittable == true"),
            object: element
        )
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
