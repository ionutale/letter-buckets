import UIKit
import XCTest

/// The App Store screenshot set: five app screens in the five shipped
/// languages at the two required phone sizes.
///
/// The test captures only the app UI, with no device frame and no marketing
/// overlay. `XCUIScreen.main.screenshot()` includes the system status bar; that
/// is accepted and recorded in `ios/README.md`, and the capture script sets
/// `simctl status_bar` to a deterministic 9:41 state before the run.
///
/// The full-screen PNG must be exactly 1320×2868 (6.9-inch, iPhone 16 Pro Max)
/// or 1242×2688 (6.5-inch, iPhone 11 Pro Max). Any other simulator is skipped
/// so the regular UI suite stays green on an iPhone 16 Pro.
final class ScreenshotTests: XCTestCase {
    private struct StoreSize {
        let folder: String
        let width: Int
        let height: Int
    }

    private static let storeSizes = [
        StoreSize(folder: "6.9-inch", width: 1320, height: 2868),
        StoreSize(folder: "6.5-inch", width: 1242, height: 2688)
    ]

    private static let screens = [
        "home",
        "level-map",
        "word-panel",
        "level-complete",
        "album"
    ]

    private var storeSize: StoreSize!

    override func setUpWithError() throws {
        continueAfterFailure = false
        storeSize = try currentStoreSize()
    }

    func testEnglishScreenshots() throws {
        try captureScreenshotSet(locale: "en-US", code: "en")
    }

    func testItalianScreenshots() throws {
        try captureScreenshotSet(locale: "it", code: "it")
    }

    func testRomanianScreenshots() throws {
        try captureScreenshotSet(locale: "ro", code: "ro")
    }

    func testGermanScreenshots() throws {
        try captureScreenshotSet(locale: "de-DE", code: "de")
    }

    func testRussianScreenshots() throws {
        try captureScreenshotSet(locale: "ru", code: "ru")
    }

    // MARK: - Set

    private func captureScreenshotSet(locale: String, code: String) throws {
        let directory = Self.outputRoot
            .appendingPathComponent(locale, isDirectory: true)
            .appendingPathComponent(storeSize.folder, isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        try captureNavigationScreens(code: code, directory: directory)
        try captureCompletionScreen(code: code, directory: directory)

        for screen in Self.screens {
            let url = directory.appendingPathComponent("\(screen).png")
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: url.path),
                "Missing App Store screenshot \(locale)/\(storeSize.folder)/\(screen).png."
            )
            guard let image = UIImage(contentsOfFile: url.path), let cgImage = image.cgImage else {
                XCTFail("Could not read \(url.lastPathComponent) for \(locale).")
                continue
            }
            XCTAssertEqual(
                cgImage.width,
                storeSize.width,
                "\(screen).png must be \(storeSize.width) px wide on the \(storeSize.folder) set."
            )
            XCTAssertEqual(
                cgImage.height,
                storeSize.height,
                "\(screen).png must be \(storeSize.height) px tall on the \(storeSize.folder) set."
            )
        }
    }

    private func captureNavigationScreens(code: String, directory: URL) throws {
        let app = launch(code: code, extraArguments: ["--ui-test-screenshot"])

        let play = app.buttons["home.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 20), "The home did not appear.")
        settle()
        try save("home", to: directory)

        play.tap()
        XCTAssertTrue(
            app.buttons["map.back"].waitForExistence(timeout: 10),
            "Play must open the level map."
        )
        let currentLevel = app.buttons["map.level.10"]
        XCTAssertTrue(
            currentLevel.waitForExistence(timeout: 10),
            "The screenshot save must open the map on chapter 1 with level 10 ready."
        )
        settle()
        try save("level-map", to: directory)

        currentLevel.tap()
        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 10),
            "Level 10 did not open from the map."
        )
        let bucket = app.buttons["level.bucket.0"]
        XCTAssertTrue(bucket.waitForExistence(timeout: 5), "The first bucket is missing.")
        bucket.tap()
        XCTAssertTrue(
            app.buttons["wordPanel.close"].waitForExistence(timeout: 10),
            "Tapping a bucket did not open the word panel."
        )
        settle()
        try save("word-panel", to: directory)

        app.buttons["wordPanel.close"].tap()
        XCTAssertTrue(
            app.buttons["level.back"].waitForExistence(timeout: 10),
            "Closing the word panel must reveal the level."
        )
        app.buttons["level.back"].tap()
        XCTAssertTrue(
            app.buttons["map.back"].waitForExistence(timeout: 10),
            "The level back action must return to the map."
        )
        app.buttons["map.back"].tap()
        XCTAssertTrue(
            app.buttons["home.album"].waitForExistence(timeout: 10),
            "The map back action must return home."
        )
        app.buttons["home.album"].tap()
        XCTAssertTrue(
            app.descendants(matching: .any)["album.count"].waitForExistence(timeout: 10),
            "The album did not open."
        )
        // The pager seeds to the current chapter on the first layout pass.
        settle(0.8)
        try save("album", to: directory)
    }

    private func captureCompletionScreen(code: String, directory: URL) throws {
        let app = launch(
            code: code,
            extraArguments: ["--ui-test-screenshot-complete"]
        )

        XCTAssertTrue(
            app.descendants(matching: .any)["complete"].waitForExistence(timeout: 20),
            "The deterministic completion fixture did not present its card."
        )
        XCTAssertTrue(
            app.buttons["complete.next"].waitForExistence(timeout: 5),
            "The completion card must offer its next action."
        )
        settle()
        try save("level-complete", to: directory)
    }

    private func launch(code: String, extraArguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "--ui-test",
            "--ui-test-no-hints",
            "--ui-test-language=\(code)"
        ] + extraArguments
        app.launch()
        return app
    }

    // MARK: - Capture

    private func save(_ name: String, to directory: URL) throws {
        let screenshot = XCUIScreen.main.screenshot()
        let data = screenshot.pngRepresentation
        let url = directory.appendingPathComponent("\(name).png")
        try data.write(to: url, options: .atomic)

        guard let image = UIImage(data: data), let cgImage = image.cgImage else {
            XCTFail("The \(name) screenshot is not a readable PNG.")
            return
        }
        XCTAssertEqual(
            cgImage.width,
            storeSize.width,
            "\(name).png must be captured at native \(storeSize.width) px width."
        )
        XCTAssertEqual(
            cgImage.height,
            storeSize.height,
            "\(name).png must be captured at native \(storeSize.height) px height."
        )
    }

    /// Let SwiftUI finish the route transition, the pager scroll and the
    /// one-shot entrance animations before the frame is taken.
    private func settle(_ seconds: TimeInterval = 0.5) {
        Thread.sleep(forTimeInterval: seconds)
    }

    // MARK: - Environment

    /// The screenshot run is only valid on the two App Store phone sizes.
    private func currentStoreSize() throws -> StoreSize {
        let screenshot = XCUIScreen.main.screenshot()
        guard let image = UIImage(data: screenshot.pngRepresentation),
              let cgImage = image.cgImage
        else {
            throw XCTSkip("Could not read the simulator screen size.")
        }
        let match = Self.storeSizes.first {
            $0.width == cgImage.width && $0.height == cgImage.height
        }
        guard let match else {
            throw XCTSkip(
                "Store screenshots need a 1320×2868 or 1242×2688 simulator; "
                    + "this screen is \(cgImage.width)×\(cgImage.height)."
            )
        }
        return match
    }

    /// `ios/AppStore/screenshots`, derived from this file's compiled path.
    private static var outputRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // LetterBucketsUITests
            .deletingLastPathComponent() // ios
            .appendingPathComponent("AppStore/screenshots", isDirectory: true)
    }
}
