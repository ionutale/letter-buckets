import Foundation

/// The two requests the downloader needs, scoped to one pack.
///
/// The brief's `file(path:)` had no pack context, so both methods take a
/// `PackLocation` explicitly. Task 10/11/12 construct an
/// `URLSessionPackClient(baseURL:)` and pass the active
/// world/language/voice triple; tests pass a scripted mock.
protocol PackClient: Sendable {
    /// Fetches and decodes `manifest.json` for `pack`.
    func manifest(for pack: PackLocation) async throws -> PackManifest

    /// Fetches the bytes at `path`, which is pack-relative
    /// (for example `clues/l01-w1.webp`).
    func file(at path: String, in pack: PackLocation) async throws -> Data
}

/// The production client for the Cloudflare pack host.
///
/// URL shape: `{baseURL}/{world}/{locale}/{voice}/{path}`, for example
/// `https://packs.letter-buckets.aiu-media.com/v1/p2/en/default/manifest.json`.
/// `PackConfig.baseURL` already includes `/v1`.
struct URLSessionPackClient: PackClient {
    let baseURL: URL
    private let session: URLSession

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    /// Resolves a pack-relative path to its remote URL, or `nil` when the path
    /// is absolute or would escape the pack folder.
    func url(for relativePath: String, in pack: PackLocation) -> URL? {
        guard pack.isValid, let components = PackPath.components(relativePath) else {
            return nil
        }

        var url = baseURL
        for component in pack.directoryComponents + components {
            url.appendPathComponent(component)
        }
        return url
    }

    func manifest(for pack: PackLocation) async throws -> PackManifest {
        let data = try await fetch(PackPath.manifestName, in: pack)
        do {
            return try JSONDecoder().decode(PackManifest.self, from: data)
        } catch {
            throw PackClientError.invalidManifest(detail: error.localizedDescription)
        }
    }

    func file(at path: String, in pack: PackLocation) async throws -> Data {
        try await fetch(path, in: pack)
    }

    private func fetch(_ relativePath: String, in pack: PackLocation) async throws -> Data {
        guard let url = url(for: relativePath, in: pack) else {
            throw PackClientError.unsafePath(path: relativePath)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch let error as URLError {
            throw PackClientError.transport(code: error.code)
        } catch {
            throw PackClientError.transport(code: .unknown)
        }

        guard let http = response as? HTTPURLResponse else {
            throw PackClientError.invalidResponse
        }

        switch http.statusCode {
        case 200..<300:
            return data
        case 404:
            throw PackClientError.notFound(path: relativePath)
        default:
            throw PackClientError.server(status: http.statusCode)
        }
    }
}

/// Network failures that `DownloadManager` turns into grown-up-readable copy.
enum PackClientError: Error, Equatable, Sendable {
    case notFound(path: String)
    case server(status: Int)
    case transport(code: URLError.Code)
    case invalidResponse
    case invalidManifest(detail: String)
    case unsafePath(path: String)
}
