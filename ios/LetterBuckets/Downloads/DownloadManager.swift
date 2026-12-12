import Combine
import CryptoKit
import Foundation

/// The presentation state of one pack. Equatable so SwiftUI only redraws when
/// something actually changed.
enum PackStatus: Equatable, Sendable {
    case missing
    case downloading(progress: Double)
    case ready
    case failed(message: String)

    var isReady: Bool {
        self == .ready
    }
}

/// Download failures with copy a grown-up can act on.
enum PackError: Error, Equatable, Sendable {
    case versionMismatch(expected: Int, actual: Int)
    case packMismatch(expected: String, actual: String)
    case checksumMismatch(path: String)
    case byteCountMismatch(path: String, expected: Int, actual: Int)
    case emptyManifest
    case invalidFile(path: String)
    case unsafePath(path: String)

    /// Short, calm copy for a download card or alert.
    var message: String {
        switch self {
        case .versionMismatch:
            L10n.string("errorNewerApp")
        case .packMismatch, .emptyManifest, .invalidFile, .unsafePath:
            L10n.string("errorDamagedList")
        case .checksumMismatch, .byteCountMismatch:
            L10n.string("errorDamagedDownload")
        }
    }

    /// Technical context for Debug builds and support reports.
    var detail: String {
        switch self {
        case let .versionMismatch(expected, actual):
            "Manifest version \(actual) does not match the app's \(expected)."
        case let .packMismatch(expected, actual):
            "Manifest describes \(actual), expected \(expected)."
        case let .checksumMismatch(path):
            "SHA-256 mismatch for \(path)."
        case let .byteCountMismatch(path, expected, actual):
            "\(path) is \(actual) bytes, expected \(expected)."
        case .emptyManifest:
            "The manifest lists no files."
        case let .invalidFile(path):
            "The manifest entry for \(path) is invalid."
        case let .unsafePath(path):
            "Unsafe pack path: \(path)."
        }
    }
}

/// Downloads, verifies and stores world 2–3 packs.
///
/// The published state lives on the main actor; checksum verification and file
/// writes run in task-group child tasks off the main actor. At most
/// `maxConcurrentRequests` asset requests are in flight.
@MainActor
final class DownloadManager: ObservableObject {
    /// The brief's six-request cap: at most six asset downloads at once.
    static let maxConcurrentRequests = 6

    let config: PackConfig
    private let client: PackClient
    private let store: PackStore

    /// The last known state per pack. A cache only: `status(...)` still reads
    /// the disk for a pack it has not seen, so an app relaunch recognises a
    /// completed pack without downloading it again.
    @Published private(set) var statuses: [PackLocation: PackStatus] = [:]

    /// Disk-derived states for packs the downloader has not touched yet, kept
    /// out of `@Published` so a status read during a view update never
    /// publishes. Prevents 400 file checks on every render.
    private var diskStatuses: [PackLocation: PackStatus] = [:]

    /// The raw error behind each failed status. `PackStatus.failed` stores a
    /// localized sentence, so this is what lets a language switch retranslate
    /// an existing failure instead of leaving frozen copy (R78).
    private var failures: [PackLocation: Error] = [:]

    /// `true` while the app is in the background. A pack that was downloading
    /// is cancelled and remembered, never reported as a failure: the foreground
    /// `resume()` restarts it, so leaving the app can never silently stall a
    /// download behind a row that says “needs preparing”.
    private(set) var isSuspended = false

    /// Packs interrupted by `suspend()` or requested while suspended. The
    /// partial folder stays on disk without a manifest; the normal retry path
    /// clears it before downloading again.
    private var suspendedPacks: Set<PackLocation> = []

    /// The running pipeline per pack, so `suspend()` can cancel it.
    private var pipelines: [PackLocation: Task<Void, Error>] = [:]

    init(config: PackConfig, client: PackClient, store: PackStore = PackStore()) {
        self.config = config
        self.client = client
        self.store = store
    }

    // MARK: - Public state

    func status(world: WorldID, language: AppLanguage, voice: String) -> PackStatus {
        let pack = PackLocation(world: world, language: language, voice: voice)
        if let status = statuses[pack] {
            return status
        }
        if let status = diskStatuses[pack] {
            return status
        }

        let status: PackStatus = pack.isValid && store.isReady(pack, expectedVersion: config.expectedVersion)
            ? .ready
            : .missing
        diskStatuses[pack] = status
        return status
    }

    func isReady(world: WorldID, language: AppLanguage, voice: String) -> Bool {
        status(world: world, language: language, voice: voice).isReady
    }

    /// Rebuilds the readable sentence for every failed pack after the app
    /// language changes. Successful, missing and in-flight packs are untouched,
    /// so the retry state is preserved.
    func retranslateFailures() {
        for (pack, error) in failures {
            guard case .failed = statuses[pack] else { continue }
            set(.failed(message: Self.message(for: error)), for: pack)
        }
    }

    /// Resolves a **pack-relative** path such as `plates/l01.webp` against the
    /// downloaded pack root. Returns `nil` unless the pack is ready and the
    /// file exists. World 1's nested bundle paths are not valid here.
    func localURL(
        for relativePath: String,
        world: WorldID,
        language: AppLanguage,
        voice: String
    ) -> URL? {
        guard isReady(world: world, language: language, voice: voice) else {
            return nil
        }
        let pack = PackLocation(world: world, language: language, voice: voice)
        return store.localURL(for: relativePath, in: pack)
    }

    // MARK: - Downloads

    /// Ensures one pack is on disk, downloading it when needed.
    ///
    /// A retry always starts from an empty pack folder: the previous partial
    /// pack is cleared, so a failed attempt can never leave a half pack that
    /// looks ready.
    func ensurePack(world: WorldID, language: AppLanguage, voice: String) async {
        let pack = PackLocation(world: world, language: language, voice: voice)

        if case .downloading = statuses[pack] {
            return
        }
        if pack.isValid, store.isReady(pack, expectedVersion: config.expectedVersion) {
            set(.ready, for: pack)
            return
        }
        // A request that arrives while the app is in the background is kept for
        // the foreground resume instead of starting a download the system will
        // suspend anyway.
        if isSuspended {
            suspendedPacks.insert(pack)
            return
        }

        set(.downloading(progress: 0), for: pack)

        let task = Task { try await self.download(pack) }
        pipelines[pack] = task
        defer { pipelines[pack] = nil }

        do {
            try await task.value
            failures[pack] = nil
            set(.ready, for: pack)
        } catch {
            if isSuspended || Self.isCancellation(error) {
                // Paused, not failed: no error row, and `resume()` retries it.
                suspendedPacks.insert(pack)
                set(.missing, for: pack)
                return
            }
            failures[pack] = error
            set(.failed(message: Self.message(for: error)), for: pack)
        }
    }

    /// Pauses every in-flight pack because the app left the foreground. The
    /// partial pack never carries its completion manifest, so it can never look
    /// ready, and `resume()` starts it again from an empty folder.
    func suspend() {
        guard !isSuspended else { return }
        isSuspended = true
        for (pack, task) in pipelines {
            suspendedPacks.insert(pack)
            task.cancel()
        }
    }

    /// Restarts the packs interrupted by `suspend()`, in world order. Called
    /// when the app returns to the foreground.
    func resume() async {
        guard isSuspended else { return }
        isSuspended = false

        let packs = suspendedPacks.sorted {
            ($0.world.rawValue, $0.language.rawValue, $0.voice)
                < ($1.world.rawValue, $1.language.rawValue, $1.voice)
        }
        suspendedPacks.removeAll()

        for pack in packs {
            await ensurePack(world: pack.world, language: pack.language, voice: pack.voice)
        }
    }

    /// Downloads only worlds 2 and 3 for the active language and voice. World 1
    /// is bundled and never downloaded.
    func downloadAllWorlds(language: AppLanguage, voice: String) async {
        for world in [WorldID.p2, .p3] {
            await ensurePack(world: world, language: language, voice: voice)
        }
    }

    // MARK: - Download pipeline

    private func download(_ pack: PackLocation) async throws {
        guard pack.isValid else {
            throw PackError.unsafePath(path: pack.voice)
        }

        let manifest = try await client.manifest(for: pack)

        guard manifest.version == config.expectedVersion else {
            throw PackError.versionMismatch(expected: config.expectedVersion, actual: manifest.version)
        }
        guard manifest.world == pack.world.rawValue,
              manifest.language == pack.language.rawValue,
              manifest.voice == pack.voice
        else {
            throw PackError.packMismatch(
                expected: "\(pack.world.rawValue)/\(pack.language.rawValue)/\(pack.voice)",
                actual: "\(manifest.world)/\(manifest.language)/\(manifest.voice)"
            )
        }
        guard !manifest.files.isEmpty else {
            throw PackError.emptyManifest
        }

        // Validate every entry before summing: decoding accepts Int.max and
        // negative sizes, and an overflowing sum must fail readably rather
        // than trap.
        for file in manifest.files {
            guard PackPath.isSafeRelative(file.path) else {
                throw PackError.unsafePath(path: file.path)
            }
            guard file.bytes >= 0 else {
                throw PackError.invalidFile(path: file.path)
            }
        }

        var declaredBytes = 0
        for file in manifest.files {
            let (sum, overflow) = declaredBytes.addingReportingOverflow(file.bytes)
            guard !overflow else {
                throw PackError.invalidFile(path: PackPath.manifestName)
            }
            declaredBytes = sum
        }
        guard declaredBytes == manifest.totalBytes else {
            throw PackError.invalidFile(path: PackPath.manifestName)
        }

        // Clear before downloading: a retry must not inherit stray files from
        // the failed attempt.
        try store.clear(pack)
        try store.prepare(pack)

        let client = self.client
        let store = self.store
        let files = manifest.files
        var completed = 0

        try await withThrowingTaskGroup(of: Void.self) { group in
            var next = 0
            let initial = min(Self.maxConcurrentRequests, files.count)

            for _ in 0..<initial {
                let file = files[next]
                next += 1
                group.addTask {
                    try await Self.downloadAndVerify(file, in: pack, client: client, store: store)
                }
            }

            while try await group.next() != nil {
                completed += 1
                set(.downloading(progress: Double(completed) / Double(files.count)), for: pack)

                if next < files.count {
                    let file = files[next]
                    next += 1
                    group.addTask {
                        try await Self.downloadAndVerify(file, in: pack, client: client, store: store)
                    }
                }
            }
        }

        // The completion marker is last: a partial pack never has one.
        try store.writeManifest(manifest, for: pack)
    }

    /// Runs off the main actor: fetch, verify, then write atomically. A bad
    /// file is removed so it can never be used by a later read.
    private nonisolated static func downloadAndVerify(
        _ file: PackFile,
        in pack: PackLocation,
        client: PackClient,
        store: PackStore
    ) async throws {
        let data = try await client.file(at: file.path, in: pack)

        guard data.count == file.bytes else {
            try? store.remove(file.path, in: pack)
            throw PackError.byteCountMismatch(
                path: file.path,
                expected: file.bytes,
                actual: data.count
            )
        }
        guard sha256(data) == file.sha256.lowercased() else {
            try? store.remove(file.path, in: pack)
            throw PackError.checksumMismatch(path: file.path)
        }

        try store.write(data, to: file.path, in: pack)
    }

    nonisolated static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// `Task.cancel()` surfaces as `CancellationError` for our own sleeps and as
    /// `URLError.cancelled` from URLSession. Either one is a pause, not a pack
    /// failure.
    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError {
            return true
        }
        if let error = error as? URLError, error.code == .cancelled {
            return true
        }
        return false
    }

    // MARK: - Status and copy

    private func set(_ status: PackStatus, for pack: PackLocation) {
        if statuses[pack] != status {
            statuses[pack] = status
        }
    }

    /// Maps every expected failure to readable copy. Task 10/15 may show this
    /// directly; unknown errors still produce a readable message.
    static func message(for error: Error) -> String {
        if let error = error as? PackError {
            return error.message
        }
        if let error = error as? PackClientError {
            switch error {
            case .notFound:
                return L10n.string("errorPackUnavailable")
            case .server:
                return L10n.string("errorServerBusy")
            case let .transport(code):
                return transportMessage(for: code)
            case .invalidResponse:
                return L10n.string("errorUnexpectedResponse")
            case .invalidManifest, .unsafePath:
                return L10n.string("errorDamagedList")
            }
        }
        if let error = error as? URLError {
            return transportMessage(for: error.code)
        }
        return L10n.string("errorDownloadIncomplete")
    }

    private static func transportMessage(for code: URLError.Code) -> String {
        switch code {
        case .notConnectedToInternet,
             .networkConnectionLost,
             .cannotConnectToHost,
             .cannotFindHost,
             .dnsLookupFailed,
             .dataNotAllowed,
             .internationalRoamingOff:
            L10n.string("offline")
        case .timedOut:
            L10n.string("errorTimeout")
        default:
            L10n.string("errorDownloadIncomplete")
        }
    }
}
