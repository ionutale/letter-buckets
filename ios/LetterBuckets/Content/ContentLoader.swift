import Foundation

/// Loads the bundled content that the app ships with.
///
/// Only world 1 assets live in the app bundle. Worlds 2–3 are downloaded later;
/// their paths are exposed as-is and resolved against the pack root by the
/// download store, so a missing pack never fails content loading.
enum ContentLoader {
    static let contentFolderName = "Content"
    static let contentFileName = "content.json"

    /// Decodes `Content/content.json` from `bundle`.
    ///
    /// - Throws: A `ContentError` with a readable message for every failure.
    static func load(bundle: Bundle) throws -> ContentBundle {
        guard let url = contentURL(in: bundle) else {
            throw ContentError.missingContent(bundlePath: bundle.bundlePath)
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw ContentError.unreadableContent(detail: "Reading \(url.path) failed: \(error.localizedDescription)")
        }

        return try decode(data)
    }

    /// Decodes raw content bytes. Exposed so the failure surface can be tested
    /// without a bundle.
    static func decode(_ data: Data) throws -> ContentBundle {
        do {
            return try JSONDecoder().decode(ContentBundle.self, from: data)
        } catch {
            throw ContentError.invalidContent(detail: describe(error))
        }
    }

    /// Resolves a flat, export-relative world 1 asset path under
    /// `bundle/Content/`. Returns `nil` for paths that are not present — in
    /// particular worlds 2–3, whose assets live in a downloaded pack.
    static func assetURL(for relativePath: String, in bundle: Bundle) -> URL? {
        guard !relativePath.isEmpty,
              let contentRoot = bundle.resourceURL?
                  .appendingPathComponent(contentFolderName, isDirectory: true)
        else {
            return nil
        }

        let url = contentRoot.appendingPathComponent(relativePath)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    static func contentURL(in bundle: Bundle) -> URL? {
        guard let contentRoot = bundle.resourceURL?
            .appendingPathComponent(contentFolderName, isDirectory: true)
        else {
            return nil
        }

        let url = contentRoot.appendingPathComponent(contentFileName, isDirectory: false)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private static func describe(_ error: Error) -> String {
        guard let decodingError = error as? DecodingError else {
            return error.localizedDescription
        }

        switch decodingError {
        case let .keyNotFound(key, context):
            return "Missing key \"\(key.stringValue)\" at \(path(context.codingPath))."
        case let .typeMismatch(type, context):
            return "Expected \(type) at \(path(context.codingPath))."
        case let .valueNotFound(type, context):
            return "Missing \(type) value at \(path(context.codingPath))."
        case let .dataCorrupted(context):
            return "Invalid JSON at \(path(context.codingPath)): \(context.debugDescription)"
        @unknown default:
            return error.localizedDescription
        }
    }

    private static func path(_ codingPath: [CodingKey]) -> String {
        guard !codingPath.isEmpty else { return "the root object" }
        return codingPath
            .map { key in key.intValue.map { "[\($0)]" } ?? key.stringValue }
            .joined(separator: ".")
    }
}

/// A content failure that can be shown to a grown-up without crashing the app.
enum ContentError: Error, Equatable {
    /// `Content/content.json` is absent from the bundle.
    case missingContent(bundlePath: String)
    /// The file exists but could not be read.
    case unreadableContent(detail: String)
    /// The file was read but does not match the export contract.
    case invalidContent(detail: String)

    /// Short, calm copy for the error screen.
    var message: String {
        switch self {
        case .missingContent, .unreadableContent, .invalidContent:
            "The built-in content is missing or damaged. Reinstall Letter Buckets to restore it."
        }
    }

    /// Technical context for Debug builds and support reports.
    var detail: String {
        switch self {
        case let .missingContent(bundlePath):
            "Content/\(ContentLoader.contentFileName) was not found in \(bundlePath)."
        case let .unreadableContent(detail), let .invalidContent(detail):
            detail
        }
    }
}

/// Class anchor for `Bundle(for:)` so tests and support code can find the
/// bundle that contains the app module rather than the unit-test bundle.
final class ContentBundleAnchor {}
