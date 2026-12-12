import XCTest
@testable import LetterBuckets

/// The Game Center service: silent authentication, best-language milestones,
/// idempotent reporting and failure tolerance.
///
/// Every test injects a fake client. No test talks to Game Center, the network
/// or a real save.
@MainActor
final class GameCenterServiceTests: XCTestCase {
    // MARK: - Fake client

    @MainActor
    private final class FakeClient: GameCenterClient {
        var authenticationResult = true
        var authenticateCalls = 0
        var reportError: Error?
        var reportedBatches: [[String]] = []
        var presentCalls = 0

        func authenticate() async -> Bool {
            authenticateCalls += 1
            return authenticationResult
        }

        func report(_ ids: [String]) async throws {
            if let reportError {
                throw reportError
            }
            reportedBatches.append(ids)
        }

        func presentAchievements() async {
            presentCalls += 1
        }

        var reportedIDs: [String] {
            reportedBatches.flatMap { $0 }
        }
    }

    private struct TestError: Error {}

    /// A snapshot with levels spread across the three worlds, so `levels: 100`
    /// is a legal 50 + 50 (and `levels: 150` is 50 + 50 + 50).
    private func progress(levels: Int, words: Int? = nil) -> AchievementProgress {
        var remaining = max(0, levels)
        var cleared: [WorldID: Int] = [:]
        for world in WorldID.allCases {
            let count = min(50, remaining)
            cleared[world] = count
            remaining -= count
        }
        return AchievementProgress(
            clearedLevels: [.en: cleared],
            wordsCompleted: [.en: words ?? levels * 3]
        )
    }

    private func makeService(
        authenticated: Bool = true
    ) async -> (service: GameCenterService, client: FakeClient) {
        let client = FakeClient()
        client.authenticationResult = authenticated
        let service = GameCenterService(client: client)
        _ = await service.authenticate()
        return (service, client)
    }

    // MARK: - Authentication

    func testAuthenticationUpdatesTheObservableState() async {
        let client = FakeClient()
        client.authenticationResult = true
        let service = GameCenterService(client: client)

        XCTAssertFalse(service.isAuthenticated, "A new service starts signed out.")
        let result = await service.authenticate()

        XCTAssertTrue(result)
        XCTAssertTrue(service.isAuthenticated)
        XCTAssertEqual(client.authenticateCalls, 1)
    }

    func testAFailedAuthenticationLeavesTheServiceSignedOut() async {
        let client = FakeClient()
        client.authenticationResult = false
        let service = GameCenterService(client: client)

        let result = await service.authenticate()

        XCTAssertFalse(result)
        XCTAssertFalse(service.isAuthenticated)
        XCTAssertEqual(client.authenticateCalls, 1)
    }

    // MARK: - Reporting guards

    func testReportingBeforeSignInNeverCallsTheClient() async {
        let client = FakeClient()
        let service = GameCenterService(client: client)

        await service.report(progress: progress(levels: 150, words: 450))

        XCTAssertFalse(service.isAuthenticated)
        XCTAssertEqual(client.reportedBatches.count, 0)
    }

    func testAThrowingClientNeverThrowsAndRetriesLater() async {
        let (service, client) = await makeService()
        client.reportError = TestError()

        await service.report(progress: progress(levels: 10))

        XCTAssertEqual(client.reportedBatches.count, 0, "A failed report is not recorded.")

        // The failure must not mark the achievement as reported: the next
        // completion retries it.
        client.reportError = nil
        await service.report(progress: progress(levels: 10))

        XCTAssertEqual(client.reportedBatches.count, 1)
        XCTAssertTrue(client.reportedIDs.contains("levels_10"))
    }

    func testAnEmptyReportNeverCallsTheClient() async {
        let (service, client) = await makeService()

        await service.report(progress: AchievementProgress())

        XCTAssertEqual(client.reportedBatches.count, 0)
    }

    // MARK: - Idempotence and thresholds

    func testThresholdsAreReportedOnceAndOnlyNewIdsFollow() async {
        let (service, client) = await makeService()

        await service.report(progress: progress(levels: 10))
        XCTAssertEqual(client.reportedBatches.count, 1)
        XCTAssertTrue(client.reportedIDs.contains("levels_10"))
        XCTAssertTrue(client.reportedIDs.contains("chapter_p1_1"))
        XCTAssertFalse(client.reportedIDs.contains("levels_50"))

        // The same snapshot, and the same threshold crossed again, report
        // nothing new.
        await service.report(progress: progress(levels: 10))
        await service.report(progress: progress(levels: 11))
        XCTAssertEqual(
            client.reportedBatches.count,
            1,
            "Duplicate reports are idempotent."
        )

        await service.report(progress: progress(levels: 50))
        XCTAssertEqual(client.reportedBatches.count, 2)
        XCTAssertTrue(client.reportedIDs.contains("levels_50"))
        XCTAssertTrue(client.reportedIDs.contains("world_p1"))
        XCTAssertEqual(
            client.reportedBatches[1].filter { $0 == "levels_10" }.count,
            0,
            "An already-earned milestone is never sent again."
        )

        await service.report(progress: progress(levels: 50))
        XCTAssertEqual(client.reportedBatches.count, 2)
    }

    func testAllFiveMilestonesAndWorldsAreReportedAsProgressArrives() async {
        let (service, client) = await makeService()

        await service.report(progress: progress(levels: 150, words: 450))

        let ids = Set(client.reportedIDs)
        for id in [
            "levels_10", "levels_50", "levels_100", "levels_150", "words_450",
            "world_p1", "world_p2", "world_p3",
            "chapter_p1_1", "chapter_p1_5", "chapter_p2_1", "chapter_p2_5",
            "chapter_p3_1", "chapter_p3_5"
        ] {
            XCTAssertTrue(ids.contains(id), "Expected \(id) in \(client.reportedIDs).")
        }
        XCTAssertEqual(
            client.reportedBatches.count,
            1,
            "One batch carries everything already earned."
        )
    }

    func testBestSingleLanguageProgressDrivesMilestones() async {
        let (service, client) = await makeService()
        let split = AchievementProgress(
            clearedLevels: [
                .en: [.p1: 30],
                .it: [.p1: 20]
            ],
            wordsCompleted: [.en: 200, .it: 150]
        )

        await service.report(progress: split)

        XCTAssertTrue(client.reportedIDs.contains("levels_10"))
        XCTAssertFalse(
            client.reportedIDs.contains("levels_50"),
            "30 and 20 are each below 50; the service must not sum languages."
        )
        XCTAssertFalse(client.reportedIDs.contains("words_450"))

        let best = AchievementProgress(
            clearedLevels: [
                .en: [.p1: 30],
                .it: [.p1: 50]
            ],
            wordsCompleted: [.en: 200, .it: 450]
        )
        await service.report(progress: best)

        XCTAssertTrue(client.reportedIDs.contains("levels_50"))
        XCTAssertTrue(client.reportedIDs.contains("words_450"))
    }

    // MARK: - Presenting

    func testPresentForwardsTheSystemScreen() async {
        let client = FakeClient()
        let service = GameCenterService(client: client)

        await service.present()
        XCTAssertEqual(client.presentCalls, 1)

        _ = await service.authenticate()
        await service.present()
        XCTAssertEqual(client.presentCalls, 2)
    }

    func testPresentNeverThrowsForASignedOutPlayer() async {
        let (service, client) = await makeService(authenticated: false)

        await service.present()

        XCTAssertFalse(service.isAuthenticated)
        XCTAssertEqual(
            client.presentCalls,
            1,
            "The grown-ups button still presents the system sign-in/achievements screen."
        )
    }
}
