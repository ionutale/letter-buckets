import Foundation

/// One asset inside a world 2–3 pack.
///
/// `path` is pack-relative and flat (`plates/l01.webp`,
/// `clues/l01-w1.webp`, `clips/l01-w1.mp3`, `stickers/l01.webp`). World 1
/// paths are nested and bundled; never decode one of those against a pack.
struct PackFile: Codable, Equatable, Hashable, Sendable {
    let path: String
    let bytes: Int
    let sha256: String
}

/// The `manifest.json` written by `scripts/build-ios-packs.mjs`.
///
/// `totalBytes` excludes the manifest itself. The manifest is the last file
/// written into a pack folder, so its presence is what marks a pack complete.
struct PackManifest: Codable, Equatable, Sendable {
    let version: Int
    let world: String
    let language: String
    let voice: String
    let totalBytes: Int
    let files: [PackFile]
}

/// The scope of one downloadable pack: one world, one language, one narrator.
///
/// `voice` is `"default"` for the four non-Italian languages, or one of the
/// five Italian narrator ids (`narratrice`, `chiara`, `marco`, `lucia`,
/// `giovane`).
struct PackLocation: Hashable, Sendable {
    let world: WorldID
    let language: AppLanguage
    let voice: String

    init(world: WorldID, language: AppLanguage, voice: String) {
        self.world = world
        self.language = language
        self.voice = voice
    }

    /// `v1/{world}/{locale}/{voice}`, relative to the storage root.
    var directoryComponents: [String] {
        [world.rawValue, language.rawValue, voice]
    }

    /// `voice` must be a single safe path component; everything else is
    /// validated when a path is resolved, never trusted from a manifest.
    var isValid: Bool {
        PackPath.isSingleComponent(voice)
    }
}

/// How the app reaches the pack host.
///
/// `expectedVersion` is the bundled `ContentBundle.version`; a manifest with a
/// different version is rejected before any asset is downloaded.
struct PackConfig: Equatable, Sendable {
    let baseURL: URL
    let expectedVersion: Int

    /// The production pack host, live only after explicit approval (R28).
    ///
    /// The `v1` prefix is part of this constant: manifests live at
    /// `{baseURL}/{world}/{locale}/{voice}/manifest.json`. Do not call this
    /// host from tests or CI; the mock client covers the downloader.
    static let liveBaseURL = URL(string: "https://packs.letter-buckets.aiu-media.com/v1")!
}

/// Validation shared by the HTTP client and the on-disk store.
enum PackPath {
    /// The manifest name inside a pack folder. Never listed in `files`.
    static let manifestName = "manifest.json"

    /// Splits a safe, forward-slash, pack-relative path, or returns `nil`.
    ///
    /// Rejects empty strings, absolute paths, backslashes, NUL bytes, `.`/
    /// `..` components and repeated separators.
    static func components(_ path: String) -> [String]? {
        guard !path.isEmpty,
              !path.hasPrefix("/"),
              !path.contains("\\"),
              !path.contains("\0")
        else {
            return nil
        }

        let components = path
            .split(separator: "/", omittingEmptySubsequences: false)
            .map(String.init)

        guard components.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }) else {
            return nil
        }
        return components
    }

    static func isSafeRelative(_ path: String) -> Bool {
        components(path) != nil
    }

    /// True for a single path component such as `default` or `narratrice`.
    static func isSingleComponent(_ name: String) -> Bool {
        guard let components = components(name) else { return false }
        return components.count == 1
    }
}
