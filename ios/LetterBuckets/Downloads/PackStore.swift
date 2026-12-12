import Foundation

/// Owns the downloaded pack tree:
/// `Application Support/Worlds/v1/{world}/{locale}/{voice}/`.
///
/// The root is injectable so tests never touch the real Application Support
/// folder. `manifest.json` is written last and is the only completion marker:
/// a folder with assets but no manifest is a partial pack and never `ready`.
struct PackStore: Sendable {
    static let rootFolderName = "Worlds"
    static let versionFolder = "v1"

    /// `Application Support/Worlds` in production; a temp folder in tests.
    let root: URL

    init(root: URL = PackStore.defaultRoot) {
        self.root = root
    }

    static var defaultRoot: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support.appendingPathComponent(rootFolderName, isDirectory: true)
    }

    // MARK: - Paths

    /// `root/v1/{world}/{locale}/{voice}`.
    func packDirectory(for pack: PackLocation) -> URL {
        var url = root.appendingPathComponent(Self.versionFolder, isDirectory: true)
        for component in pack.directoryComponents {
            url.appendPathComponent(component, isDirectory: true)
        }
        return url
    }

    /// Resolves a pack-relative asset path under the pack root without checking
    /// whether it exists. Returns `nil` for unsafe or escaping paths.
    func fileURL(for relativePath: String, in pack: PackLocation) -> URL? {
        guard pack.isValid, let components = PackPath.components(relativePath) else {
            return nil
        }

        let base = packDirectory(for: pack).standardizedFileURL
        var url = base
        for component in components {
            url.appendPathComponent(component)
        }
        let candidate = url.standardizedFileURL

        // Defence in depth: the sanitised components cannot escape, but keep
        // the invariant here too if the resolution rules ever change.
        guard candidate.path.hasPrefix(base.path + "/") else { return nil }
        return candidate
    }

    /// The local URL for an existing asset, or `nil` when it is absent.
    ///
    /// `relativePath` is pack-relative and flat, for example
    /// `plates/l01.webp` — not a world 1 nested path.
    func localURL(for relativePath: String, in pack: PackLocation) -> URL? {
        guard let url = fileURL(for: relativePath, in: pack),
              FileManager.default.fileExists(atPath: url.path)
        else {
            return nil
        }
        return url
    }

    // MARK: - Readiness

    /// A pack is ready only when its manifest decodes, matches
    /// `expectedVersion` (the bundled content version), names the same scope,
    /// lists at least one file and every listed file is present with the
    /// expected byte count.
    func isReady(_ pack: PackLocation, expectedVersion: Int) -> Bool {
        guard pack.isValid,
              let manifest = readManifest(pack),
              manifest.version == expectedVersion,
              manifest.world == pack.world.rawValue,
              manifest.language == pack.language.rawValue,
              manifest.voice == pack.voice,
              !manifest.files.isEmpty
        else {
            return false
        }

        return manifest.files.allSatisfy { file in
            guard file.bytes >= 0,
                  let url = fileURL(for: file.path, in: pack),
                  let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
                  values.fileSize == file.bytes
            else {
                return false
            }
            return true
        }
    }

    func readManifest(_ pack: PackLocation) -> PackManifest? {
        guard let url = fileURL(for: PackPath.manifestName, in: pack),
              let data = try? Data(contentsOf: url)
        else {
            return nil
        }
        return try? JSONDecoder().decode(PackManifest.self, from: data)
    }

    // MARK: - Write

    /// Creates the pack folder and marks the whole `Worlds` tree as excluded
    /// from iCloud backup. Safe to call repeatedly.
    func prepare(_ pack: PackLocation) throws {
        guard pack.isValid else {
            throw PackError.unsafePath(path: pack.voice)
        }

        excludeFromBackup(root)
        let directory = packDirectory(for: pack)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        excludeFromBackup(directory)
    }

    /// Removes a partial or complete pack before a fresh download.
    func clear(_ pack: PackLocation) throws {
        guard pack.isValid else {
            throw PackError.unsafePath(path: pack.voice)
        }

        let directory = packDirectory(for: pack)
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }

    /// Atomically writes one verified asset. `manifest.json` cannot be written
    /// through this path so a failed download can never look complete.
    func write(_ data: Data, to relativePath: String, in pack: PackLocation) throws {
        guard relativePath != PackPath.manifestName else {
            throw PackError.unsafePath(path: relativePath)
        }
        guard let url = fileURL(for: relativePath, in: pack) else {
            throw PackError.unsafePath(path: relativePath)
        }

        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }

    /// Writes the completion marker after every asset has been verified.
    func writeManifest(_ manifest: PackManifest, for pack: PackLocation) throws {
        guard let url = fileURL(for: PackPath.manifestName, in: pack) else {
            throw PackError.unsafePath(path: PackPath.manifestName)
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(manifest)

        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }

    /// Deletes a file that failed verification, if a previous attempt left one.
    func remove(_ relativePath: String, in pack: PackLocation) throws {
        guard let url = fileURL(for: relativePath, in: pack) else {
            throw PackError.unsafePath(path: relativePath)
        }
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    // MARK: - Backup

    private func excludeFromBackup(_ url: URL) {
        if !FileManager.default.fileExists(atPath: url.path) {
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }

        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var mutableURL = url
        try? mutableURL.setResourceValues(values)
    }
}
