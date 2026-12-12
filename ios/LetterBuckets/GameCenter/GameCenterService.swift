import Combine
import Foundation

/// The achievement policy layer between local progress and GameKit.
///
/// - Local progress is authoritative. Game Center is a mirror.
/// - Reporting is idempotent: each id is sent once per service lifetime. Game
///   Center itself also ignores a repeated completed achievement.
/// - Reporting never blocks a completion and never throws. A failed or
///   unauthenticated report is simply retried on the next completion.
/// - The service follows the client's persistent authentication callback, so a
///   sign-in through the system screen updates `isAuthenticated` immediately.
@MainActor
final class GameCenterService: ObservableObject, GameCenterProviding {
    @Published private(set) var isAuthenticated: Bool

    private let client: GameCenterClient
    private var reported: Set<String> = []
    private var inFlight: Set<String> = []

    init(client: GameCenterClient, isAuthenticated: Bool? = nil) {
        self.client = client
        self.isAuthenticated = isAuthenticated ?? client.isAuthenticated
        client.onAuthenticationChanged = { [weak self] authenticated in
            self?.isAuthenticated = authenticated
        }
    }

    /// Silent authentication at launch. Never presents the sign-in view; only
    /// `present()` does that.
    @discardableResult
    func authenticate() async -> Bool {
        let authenticated = await client.authenticate(presentSignIn: false)
        isAuthenticated = authenticated
        return authenticated
    }

    /// Reports every achievement the snapshot has earned but this service has
    /// not sent yet. Safe to call after every word and level completion.
    ///
    /// The ids are claimed before the network call, so two completions in the
    /// same frame cannot double-report. A failure releases them for a later
    /// retry instead of marking them earned locally.
    func report(progress: AchievementProgress) async {
        guard isAuthenticated else { return }

        let ids = AchievementCatalog.unlocked(for: progress)
            .map(\.id)
            .filter { !reported.contains($0) && !inFlight.contains($0) }
        guard !ids.isEmpty else { return }

        inFlight.formUnion(ids)
        do {
            try await client.report(ids)
            reported.formUnion(ids)
        } catch {
            // Deliberately swallowed: an offline player keeps local progress,
            // and the next completion or launch retries the batch.
        }
        inFlight.subtract(ids)
    }

    /// The explicit grown-ups action: signed in, open achievements; signed out,
    /// present the sign-in path (the handler's view or the system screen).
    func present() async {
        if isAuthenticated {
            await client.presentAchievements()
            return
        }

        let authenticated = await client.authenticate(presentSignIn: true)
        isAuthenticated = authenticated
        if authenticated {
            await client.presentAchievements()
        }
    }
}
