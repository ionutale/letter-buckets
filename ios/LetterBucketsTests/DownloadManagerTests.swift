import Combine
import CryptoKit
import XCTest
@testable import LetterBuckets

/// The pack download layer, exercised against a mock client and a temporary
/// storage root. Nothing here talks to the live pack host (R28).
@MainActor
final class DownloadManagerTests: XCTestCase {
    private static let baseURL = URL(string: "https://packs.invalid/v1")!
    private static let defaultPaths = [
        "plates/l01.webp",
        "clues/l01-w1.webp",
        "clips/l01-w1.mp3"
    ]

    private var root: URL!
    private var store: PackStore!

    override func setUpWithError() throws {
        // The copy assertions below are English. AppModelTests may leave the
        // process-local L10n language on an Italian harness; reset it (R79).
        L10n.reset()
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("letter-buckets-downloads-\(UUID().uuidString)", isDirectory: true)
        store = PackStore(root: root)
    }

    override func tearDownWithError() throws {
        L10n.reset()
        if let root {
            try? FileManager.default.removeItem(at: root)
        }
        root = nil
        store = nil
    }

    // MARK: - Fresh pack

    func testFreshWorldIsMissing() throws {
        let pack = makePack()
        let manager = makeManager(MockPackClient(manifests: [pack: makeManifest(paths: Self.defaultPaths)]))

        XCTAssertEqual(status(manager, pack), .missing)
        XCTAssertFalse(manager.isReady(world: pack.world, language: pack.language, voice: pack.voice))
        XCTAssertNil(manager.localURL(for: "plates/l01.webp", world: pack.world, language: pack.language, voice: pack.voice))
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.packDirectory(for: pack).path))
    }

    // MARK: - Success

    func testSuccessfulDownloadReportsProgressAndBecomesReady() async throws {
        let pack = makePack()
        let manifest = makeManifest(paths: Self.defaultPaths)
        let client = MockPackClient(manifests: [pack: manifest])
        let manager = makeManager(client)

        let recorder = PackStatusRecorder()
        let cancellable = manager.$statuses.sink { statuses in
            if let status = statuses[pack] {
                recorder.append(status)
            }
        }
        defer { cancellable.cancel() }

        XCTAssertEqual(status(manager, pack), .missing)
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        XCTAssertEqual(status(manager, pack), .ready)
        XCTAssertTrue(manager.isReady(world: pack.world, language: pack.language, voice: pack.voice))

        let progress = recorder.statuses.compactMap(\.downloadingProgress)
        XCTAssertEqual(progress.last, 1.0, "Progress must reach 100% before ready")
        XCTAssertTrue(progress.allSatisfy { $0 >= 0 && $0 <= 1 }, "\(progress)")
        XCTAssertEqual(progress, progress.sorted(), "Progress must not go backwards: \(progress)")

        let directory = store.packDirectory(for: pack)
        for path in Self.defaultPaths {
            XCTAssertEqual(
                try Data(contentsOf: directory.appendingPathComponent(path)),
                payload(path),
                "Wrong bytes for \(path)"
            )
        }
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: directory.appendingPathComponent("manifest.json").path),
            "The manifest is written only after every asset"
        )

        let localURL = try XCTUnwrap(
            manager.localURL(
                for: "plates/l01.webp",
                world: pack.world,
                language: pack.language,
                voice: pack.voice
            )
        )
        XCTAssertEqual(localURL.path, directory.appendingPathComponent("plates/l01.webp").path)
        XCTAssertNil(
            manager.localURL(for: "plates/l99.webp", world: pack.world, language: pack.language, voice: pack.voice)
        )
        XCTAssertNil(
            manager.localURL(for: "../manifest.json", world: pack.world, language: pack.language, voice: pack.voice)
        )
    }

    func testCompletedPackOnDiskIsReadyWithoutDownloading() async throws {
        let pack = makePack()
        let manifest = makeManifest(paths: Self.defaultPaths)
        try writePack(manifest, pack: pack)

        let client = MockPackClient(manifests: [pack: manifest])
        let manager = makeManager(client)

        XCTAssertEqual(status(manager, pack), .ready)
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        XCTAssertEqual(status(manager, pack), .ready)
        let requests = await client.manifestRequests
        XCTAssertTrue(requests.isEmpty, "A completed pack must not hit the network")
    }

    func testWrongVersionPackOnDiskIsNotReadyAndRedownloads() async throws {
        let pack = makePack()
        let stale = makeManifest(paths: Self.defaultPaths, version: 2)
        try writePack(stale, pack: pack)

        // The stale pack is complete on disk, just for the old content version.
        XCTAssertEqual(store.readManifest(pack)?.version, 2)
        XCTAssertEqual(
            try Data(contentsOf: store.packDirectory(for: pack).appendingPathComponent("plates/l01.webp")),
            payload("plates/l01.webp")
        )

        let fresh = makeManifest(paths: Self.defaultPaths, version: 1)
        let client = MockPackClient(manifests: [pack: fresh])
        let manager = makeManager(client, expectedVersion: 1)

        XCTAssertEqual(status(manager, pack), .missing, "A stale pack version must not be ready")
        XCTAssertFalse(manager.isReady(world: pack.world, language: pack.language, voice: pack.voice))
        XCTAssertNil(
            manager.localURL(for: "plates/l01.webp", world: pack.world, language: pack.language, voice: pack.voice)
        )

        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        XCTAssertEqual(status(manager, pack), .ready)
        XCTAssertEqual(store.readManifest(pack)?.version, 1, "The pack must be re-downloaded at the expected version")
        let requests = await client.manifestRequests
        XCTAssertEqual(requests, [pack], "A stale pack must trigger a fresh manifest fetch")
    }

    // MARK: - Failure and retry

    func testChecksumMismatchDeletesBadFileFailsAndRetriesCleanly() async throws {
        let pack = makePack()
        let manifest = makeManifest(paths: Self.defaultPaths)
        let client = MockPackClient(manifests: [pack: manifest])
        await client.setPayload(Data("tampered".utf8), for: "clues/l01-w1.webp")

        let manager = makeManager(client)
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        guard case let .failed(message) = status(manager, pack) else {
            return XCTFail("Expected failed, got \(status(manager, pack))")
        }
        XCTAssertTrue(message.lowercased().contains("damaged"), message)
        XCTAssertFalse(manager.isReady(world: pack.world, language: pack.language, voice: pack.voice))

        let directory = store.packDirectory(for: pack)
        let badFile = directory.appendingPathComponent("clues/l01-w1.webp")
        XCTAssertFalse(FileManager.default.fileExists(atPath: badFile.path), "The bad file must be deleted")
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: directory.appendingPathComponent("manifest.json").path),
            "A failed pack must never carry a manifest"
        )

        // Anything left behind by the failed attempt is cleared on retry.
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("stale".utf8).write(to: directory.appendingPathComponent("stale.webp"))

        await client.setPayload(payload("clues/l01-w1.webp"), for: "clues/l01-w1.webp")
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        XCTAssertEqual(status(manager, pack), .ready)
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: directory.appendingPathComponent("stale.webp").path),
            "Retry must clear the partial pack"
        )
        for path in Self.defaultPaths {
            XCTAssertEqual(try Data(contentsOf: directory.appendingPathComponent(path)), payload(path))
        }
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: directory.appendingPathComponent("manifest.json").path)
        )
    }

    func testPartialPackIsNeverReady() async throws {
        let pack = makePack()
        let manifest = makeManifest(paths: Self.defaultPaths)
        let client = MockPackClient(manifests: [pack: manifest])
        await client.setError(URLError(.timedOut), for: "clips/l01-w1.mp3")

        let manager = makeManager(client)
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        guard case .failed = status(manager, pack) else {
            return XCTFail("Expected failed, got \(status(manager, pack))")
        }
        XCTAssertFalse(manager.isReady(world: pack.world, language: pack.language, voice: pack.voice))
        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: store.packDirectory(for: pack).appendingPathComponent("manifest.json").path
            )
        )

        // Files without a manifest are not a pack either.
        let stale = makePack(.p3, .en)
        for path in Self.defaultPaths {
            try store.write(payload(path), to: path, in: stale)
        }
        XCTAssertEqual(status(manager, stale), .missing)
        XCTAssertFalse(manager.isReady(world: .p3, language: .en, voice: "default"))
    }

    func testNotFoundSetsAReadableFailure() async throws {
        let pack = makePack()
        let client = MockPackClient(manifests: [pack: makeManifest(paths: Self.defaultPaths)])
        await client.setManifestError(PackClientError.notFound(path: "manifest.json"))

        let manager = makeManager(client)
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        guard case let .failed(message) = status(manager, pack) else {
            return XCTFail("Expected failed, got \(status(manager, pack))")
        }
        XCTAssertTrue(message.lowercased().contains("not available"), message)
        XCTAssertFalse(message.isEmpty)
    }

    func testOfflineSetsAReadableFailure() async throws {
        let pack = makePack()
        let client = MockPackClient(manifests: [pack: makeManifest(paths: Self.defaultPaths)])
        await client.setManifestError(URLError(.notConnectedToInternet))

        let manager = makeManager(client)
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        guard case let .failed(message) = status(manager, pack) else {
            return XCTFail("Expected failed, got \(status(manager, pack))")
        }
        XCTAssertTrue(
            message.lowercased().contains("offline") || message.lowercased().contains("internet"),
            message
        )
    }

    /// R78: a failed row must not keep the old language after the picker
    /// changes. The raw error is re-rendered through the current L10n.
    func testFailureCopyFollowsTheAppLanguage() async throws {
        let pack = makePack()
        let client = MockPackClient(manifests: [pack: makeManifest(paths: Self.defaultPaths)])
        await client.setManifestError(URLError(.notConnectedToInternet))

        let manager = makeManager(client)
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        guard case let .failed(english) = status(manager, pack) else {
            return XCTFail("Expected failed, got \(status(manager, pack))")
        }

        L10n.setLanguage(.it)
        manager.retranslateFailures()

        guard case let .failed(italian) = status(manager, pack) else {
            return XCTFail("Expected failed, got \(status(manager, pack))")
        }
        XCTAssertEqual(
            italian,
            L10n.string("offline"),
            "A failed download row must follow the newly selected language."
        )
        XCTAssertNotEqual(italian, english, "The frozen English copy must be replaced.")
    }

    func testCorruptManifestSetsAReadableFailure() async throws {
        let pack = makePack()
        let client = MockPackClient(manifests: [pack: makeManifest(paths: Self.defaultPaths)])
        await client.setManifestError(
            PackClientError.invalidManifest(detail: "Unexpected end of file at line 1.")
        )

        let manager = makeManager(client)
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        guard case let .failed(message) = status(manager, pack) else {
            return XCTFail("Expected failed, got \(status(manager, pack))")
        }
        XCTAssertTrue(message.lowercased().contains("damaged"), message)
    }

    func testVersionMismatchFailsReadably() async throws {
        let pack = makePack()
        let manifest = makeManifest(paths: Self.defaultPaths, version: 2)
        let client = MockPackClient(manifests: [pack: manifest])
        let manager = makeManager(client, expectedVersion: 1)

        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        guard case let .failed(message) = status(manager, pack) else {
            return XCTFail("Expected failed, got \(status(manager, pack))")
        }
        XCTAssertTrue(message.lowercased().contains("update"), message)
        XCTAssertFalse(manager.isReady(world: pack.world, language: pack.language, voice: pack.voice))
        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: store.packDirectory(for: pack).appendingPathComponent("plates/l01.webp").path
            )
        )
        let requested = await client.requestedPaths
        XCTAssertTrue(requested.isEmpty, "A rejected manifest must not download assets")
    }

    func testUnsafeManifestPathFailsWithoutEscapingThePackRoot() async throws {
        let pack = makePack()
        let manifest = makeManifest(paths: ["../escaped.webp"])
        let client = MockPackClient(manifests: [pack: manifest])
        let manager = makeManager(client)

        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        guard case let .failed(message) = status(manager, pack) else {
            return XCTFail("Expected failed, got \(status(manager, pack))")
        }
        XCTAssertTrue(message.lowercased().contains("damaged"), message)
        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: root.appendingPathComponent("v1/p2/en/escaped.webp").path
            )
        )
        let requested = await client.requestedPaths
        XCTAssertTrue(requested.isEmpty)
    }

    func testOverflowingOrNegativeManifestBytesFailInsteadOfCrashing() async throws {
        let sha = String(repeating: "0", count: 64)
        let overflowingPack = makePack(.p2, .en)
        let overflowing = PackManifest(
            version: 1,
            world: "p2",
            language: "en",
            voice: "default",
            totalBytes: Int.max,
            files: [
                PackFile(path: "plates/l01.webp", bytes: Int.max, sha256: sha),
                PackFile(path: "plates/l02.webp", bytes: Int.max, sha256: sha)
            ]
        )
        let negativePack = makePack(.p3, .en)
        let negative = PackManifest(
            version: 1,
            world: "p3",
            language: "en",
            voice: "default",
            totalBytes: -1,
            files: [PackFile(path: "plates/l01.webp", bytes: -1, sha256: sha)]
        )
        let client = MockPackClient(manifests: [overflowingPack: overflowing, negativePack: negative])
        let manager = makeManager(client)

        await manager.ensurePack(world: .p2, language: .en, voice: "default")
        guard case let .failed(overflowMessage) = status(manager, overflowingPack) else {
            return XCTFail("Expected failed, got \(status(manager, overflowingPack))")
        }
        XCTAssertTrue(overflowMessage.lowercased().contains("damaged"), overflowMessage)
        XCTAssertFalse(manager.isReady(world: .p2, language: .en, voice: "default"))

        await manager.ensurePack(world: .p3, language: .en, voice: "default")
        guard case let .failed(negativeMessage) = status(manager, negativePack) else {
            return XCTFail("Expected failed, got \(status(manager, negativePack))")
        }
        XCTAssertTrue(negativeMessage.lowercased().contains("damaged"), negativeMessage)
        XCTAssertFalse(manager.isReady(world: .p3, language: .en, voice: "default"))

        let requested = await client.requestedPaths
        XCTAssertTrue(requested.isEmpty, "An invalid manifest must not download assets")
    }

    // MARK: - Scope

    func testSwitchingLanguageOrVoiceRequiresItsOwnPack() async throws {
        let english = makePack(.p2, .en)
        let italian = makePack(.p2, .it, voice: "chiara")
        let englishManifest = makeManifest(paths: Self.defaultPaths, world: .p2, language: .en)
        let italianManifest = makeManifest(
            paths: Self.defaultPaths,
            world: .p2,
            language: .it,
            voice: "chiara"
        )
        let client = MockPackClient(manifests: [english: englishManifest, italian: italianManifest])
        let manager = makeManager(client)

        await manager.ensurePack(world: .p2, language: .en, voice: "default")
        XCTAssertTrue(manager.isReady(world: .p2, language: .en, voice: "default"))

        // A different language and a different narrator are different packs.
        XCTAssertEqual(status(manager, italian), .missing)
        XCTAssertEqual(status(manager, makePack(.p2, .it, voice: "marco")), .missing)
        XCTAssertNil(
            manager.localURL(for: "plates/l01.webp", world: .p2, language: .it, voice: "chiara")
        )

        await manager.ensurePack(world: .p2, language: .it, voice: "chiara")
        XCTAssertTrue(manager.isReady(world: .p2, language: .it, voice: "chiara"))

        XCTAssertNotEqual(
            store.packDirectory(for: english).path,
            store.packDirectory(for: italian).path
        )
        XCTAssertEqual(
            manager.localURL(for: "plates/l01.webp", world: .p2, language: .it, voice: "chiara")?
                .deletingLastPathComponent().lastPathComponent,
            "plates"
        )
    }

    func testDownloadAllWorldsFetchesOnlyWorldsTwoAndThree() async throws {
        let p2 = makePack(.p2, .en)
        let p3 = makePack(.p3, .en)
        let p2Manifest = makeManifest(paths: Self.defaultPaths, world: .p2, language: .en)
        let p3Manifest = makeManifest(paths: Self.defaultPaths, world: .p3, language: .en)
        let client = MockPackClient(manifests: [p2: p2Manifest, p3: p3Manifest])
        let manager = makeManager(client)

        await manager.downloadAllWorlds(language: .en, voice: "default")

        XCTAssertTrue(manager.isReady(world: .p2, language: .en, voice: "default"))
        XCTAssertTrue(manager.isReady(world: .p3, language: .en, voice: "default"))
        XCTAssertEqual(status(manager, makePack(.p1, .en)), .missing)
        XCTAssertFalse(manager.isReady(world: .p1, language: .en, voice: "default"))

        let requests = await client.manifestRequests
        XCTAssertEqual(requests, [p2, p3], "Only world 2 then world 3, never world 1")
    }

    // MARK: - Concurrency

    func testNeverRunsMoreThanSixRequestsAtOnce() async throws {
        let paths = (1...12).map { "plates/\(String(format: "l%02d", $0)).webp" }
        let pack = makePack()
        let manifest = makeManifest(paths: paths)
        let client = MockPackClient(manifests: [pack: manifest])
        await client.setDelay(nanoseconds: 20_000_000)

        let manager = makeManager(client)
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        XCTAssertEqual(status(manager, pack), .ready)
        let peak = await client.peakActiveRequests
        XCTAssertLessThanOrEqual(peak, 6, "The six-request cap was exceeded")
        XCTAssertGreaterThan(peak, 1, "Downloads should run in parallel up to the cap")

        let directory = store.packDirectory(for: pack)
        for path in paths {
            XCTAssertTrue(FileManager.default.fileExists(atPath: directory.appendingPathComponent(path).path))
        }
    }

    // MARK: - HTTP client contract

    func testHTTPClientBuildsTheDocumentedV1URLs() throws {
        XCTAssertEqual(
            PackConfig.liveBaseURL.absoluteString,
            "https://packs.letter-buckets.aiu-media.com/v1"
        )

        let pack = makePack()
        let client = URLSessionPackClient(baseURL: PackConfig.liveBaseURL)

        XCTAssertEqual(
            client.url(for: "plates/l01.webp", in: pack)?.absoluteString,
            "https://packs.letter-buckets.aiu-media.com/v1/p2/en/default/plates/l01.webp"
        )
        XCTAssertEqual(
            client.url(for: "manifest.json", in: pack)?.absoluteString,
            "https://packs.letter-buckets.aiu-media.com/v1/p2/en/default/manifest.json"
        )
        XCTAssertNil(client.url(for: "../manifest.json", in: pack))
        XCTAssertNil(client.url(for: "/etc/passwd", in: pack))
    }

    // MARK: - Scene phase

    /// Leaving the foreground cancels an in-flight pack instead of letting it
    /// stall: the row reports “needs preparing”, never a failure, and the return
    /// to the foreground finishes both worlds.
    func testBackgroundSuspendsADownloadAndForegroundResumesIt() async throws {
        let p2 = makePack(.p2, .en)
        let p3 = makePack(.p3, .en)
        let manifests = [
            p2: makeManifest(paths: Self.defaultPaths, world: .p2, language: .en),
            p3: makeManifest(paths: Self.defaultPaths, world: .p3, language: .en)
        ]
        let client = MockPackClient(manifests: manifests)
        await client.setDelay(nanoseconds: 300_000_000)
        let manager = makeManager(client)

        let download = Task {
            await manager.downloadAllWorlds(language: .en, voice: "default")
        }
        await waitUntil { await client.requestedPaths.count >= 1 }
        manager.suspend()
        await download.value

        XCTAssertTrue(manager.isSuspended, "A background scene must pause the downloader")
        XCTAssertEqual(status(manager, p2), .missing, "A pause is not a failure")
        XCTAssertEqual(status(manager, p3), .missing, "A pause is not a failure")
        let pausedRequests = await client.manifestRequests
        XCTAssertEqual(
            pausedRequests,
            [p2],
            "World 3 must not start while the app is in the background"
        )

        // The resume is what the app does on scenePhase == .active.
        await client.setDelay(nanoseconds: 0)
        await manager.resume()

        XCTAssertFalse(manager.isSuspended)
        XCTAssertEqual(status(manager, p2), .ready)
        XCTAssertEqual(status(manager, p3), .ready, "The queued world must resume too")
        let resumedRequests = await client.manifestRequests
        XCTAssertEqual(resumedRequests, [p2, p2, p3], "Both paused worlds restart exactly once")
    }

    func testSuspendBeforeAnyDownloadKeepsTheRequestForForeground() async throws {
        let pack = makePack()
        let client = MockPackClient(manifests: [pack: makeManifest(paths: Self.defaultPaths)])
        let manager = makeManager(client)

        manager.suspend()
        await manager.ensurePack(world: pack.world, language: pack.language, voice: pack.voice)

        XCTAssertEqual(status(manager, pack), .missing)
        let pausedRequests = await client.manifestRequests
        XCTAssertTrue(pausedRequests.isEmpty, "A background request must not touch the network")

        await manager.resume()

        XCTAssertEqual(status(manager, pack), .ready)
        let resumedRequests = await client.manifestRequests
        XCTAssertEqual(resumedRequests, [pack])
    }

    // MARK: - Harness

    private func makePack(
        _ world: WorldID = .p2,
        _ language: AppLanguage = .en,
        voice: String = "default"
    ) -> PackLocation {
        PackLocation(world: world, language: language, voice: voice)
    }

    private func makeManager(_ client: PackClient, expectedVersion: Int = 1) -> DownloadManager {
        DownloadManager(
            config: PackConfig(baseURL: Self.baseURL, expectedVersion: expectedVersion),
            client: client,
            store: store
        )
    }

    private func status(_ manager: DownloadManager, _ pack: PackLocation) -> PackStatus {
        manager.status(world: pack.world, language: pack.language, voice: pack.voice)
    }

    /// Polls until the download's first asset request is in flight, so a
    /// suspend lands inside the pipeline rather than before it starts.
    private func waitUntil(
        timeout: TimeInterval = 3,
        _ condition: @escaping () async -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if await condition() { return }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTFail("Timed out waiting for the download to start")
    }

    private func makeManifest(
        paths: [String],
        world: WorldID = .p2,
        language: AppLanguage = .en,
        voice: String = "default",
        version: Int = 1
    ) -> PackManifest {
        let files = paths.map { path -> PackFile in
            let data = payload(path)
            return PackFile(path: path, bytes: data.count, sha256: Self.sha256(data))
        }
        return PackManifest(
            version: version,
            world: world.rawValue,
            language: language.rawValue,
            voice: voice,
            totalBytes: files.reduce(0) { $0 + $1.bytes },
            files: files
        )
    }

    private func writePack(_ manifest: PackManifest, pack: PackLocation) throws {
        for file in manifest.files {
            try store.write(payload(file.path), to: file.path, in: pack)
        }
        try store.writeManifest(manifest, for: pack)
    }

    private func payload(_ path: String) -> Data {
        Data("asset:\(path)".utf8)
    }

    private static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Mocks

private final class PackStatusRecorder {
    private(set) var statuses: [PackStatus] = []

    func append(_ status: PackStatus) {
        statuses.append(status)
    }
}

private extension PackStatus {
    var downloadingProgress: Double? {
        guard case let .downloading(progress) = self else { return nil }
        return progress
    }
}

/// A scripted pack host. Every pack gets its own manifest; assets are keyed by
/// their pack-relative path, which is enough because one test only downloads
/// paths with the same bytes in every pack.
private actor MockPackClient: PackClient {
    private var manifests: [PackLocation: PackManifest]
    private var manifestError: Error?
    private var payloads: [String: Data]
    private var fileErrors: [String: Error] = [:]
    private var delay: UInt64 = 0

    private(set) var manifestRequests: [PackLocation] = []
    private(set) var requestedPaths: [String] = []
    private var activeRequests = 0
    private(set) var peakActiveRequests = 0

    init(manifests: [PackLocation: PackManifest]) {
        self.manifests = manifests
        var payloads: [String: Data] = [:]
        for manifest in manifests.values {
            for file in manifest.files {
                payloads[file.path] = Data("asset:\(file.path)".utf8)
            }
        }
        self.payloads = payloads
    }

    func setPayload(_ data: Data, for path: String) {
        payloads[path] = data
    }

    func setError(_ error: Error, for path: String) {
        fileErrors[path] = error
    }

    func setManifestError(_ error: Error) {
        manifestError = error
    }

    func setDelay(nanoseconds: UInt64) {
        delay = nanoseconds
    }

    func manifest(for pack: PackLocation) async throws -> PackManifest {
        manifestRequests.append(pack)
        if let manifestError {
            throw manifestError
        }
        guard let manifest = manifests[pack] else {
            throw PackClientError.notFound(path: "manifest.json")
        }
        return manifest
    }

    func file(at path: String, in pack: PackLocation) async throws -> Data {
        requestedPaths.append(path)
        activeRequests += 1
        peakActiveRequests = max(peakActiveRequests, activeRequests)
        defer { activeRequests -= 1 }

        if delay > 0 {
            try await Task.sleep(nanoseconds: delay)
        }
        if let error = fileErrors[path] {
            throw error
        }
        guard let data = payloads[path] else {
            throw PackClientError.notFound(path: path)
        }
        return data
    }
}
