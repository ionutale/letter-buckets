import XCTest
@testable import LetterBuckets

/// The readiness gate between the home and the level map. A world that is
/// unlocked but whose pack is not on disk must open the preparation card; the
/// map is only ever entered with playable art.
@MainActor
final class AppModelTests: XCTestCase {
    private struct Harness {
        let model: AppModel
        let progress: ProgressStore
    }

    private func makeHarness() throws -> Harness {
        let content = try ContentLoader.load(bundle: Bundle(for: ContentBundleAnchor.self))

        let suite = "letter-buckets.appmodel-tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let key = "letter-buckets.appmodel-tests.save"
        defaults.set(try JSONEncoder().encode(SaveData.makeDefault(language: .en)), forKey: key)
        let progress = ProgressStore(defaults: defaults, key: key)

        let packRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("LetterBucketsAppModelTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.removeItem(at: packRoot)
        let downloads = DownloadManager(
            config: PackConfig(
                baseURL: PackConfig.liveBaseURL,
                expectedVersion: content.version
            ),
            client: NoNetworkPackClient(),
            store: PackStore(root: packRoot)
        )
        let audio = AudioEngine(
            output: SilentAudioOutput(),
            voiceURL: { _, _, _ in nil }
        )
        let model = AppModel(
            content: content,
            progress: progress,
            audio: audio,
            downloads: downloads
        )

        addTeardownBlock {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: packRoot)
        }
        return Harness(model: model, progress: progress)
    }

    func testWorldOneIsAlwaysReadyAndOpensTheMap() throws {
        let harness = try makeHarness()

        XCTAssertEqual(harness.model.availability(of: .p1), .ready)
        XCTAssertEqual(harness.model.route, .home)

        harness.model.openWorld(.p1)

        XCTAssertEqual(harness.model.activeWorld, .p1)
        XCTAssertEqual(harness.model.route, .levelMap)
        XCTAssertNil(harness.model.downloadCardWorld)
    }

    func testLockedWorldTapStaysOnTheHome() throws {
        let harness = try makeHarness()

        XCTAssertEqual(harness.model.availability(of: .p2), .locked)
        XCTAssertEqual(harness.model.availability(of: .p3), .locked)

        harness.model.openWorld(.p2)

        XCTAssertEqual(harness.model.route, .home)
        XCTAssertNil(harness.model.downloadCardWorld)
        XCTAssertEqual(harness.model.activeWorld, .p1)
    }

    func testUnlockedButUnreadyWorldOpensTheCardInsteadOfTheMap() throws {
        let harness = try makeHarness()

        for level in 1...ProgressRules.maxLevel {
            harness.progress.markLevelComplete(level: level, world: .p1, language: .en)
        }
        XCTAssertTrue(harness.progress.isWorldUnlocked(.p2, language: .en))
        XCTAssertEqual(harness.model.availability(of: .p2), .needsDownload)

        harness.model.openWorld(.p2)

        XCTAssertEqual(harness.model.downloadCardWorld, .p2)
        XCTAssertEqual(harness.model.route, .home, "An unready world must never open its map.")
        XCTAssertEqual(
            harness.model.activeWorld,
            .p1,
            "The cover keeps world 1's bundled art until world 2 is ready."
        )
    }
}
