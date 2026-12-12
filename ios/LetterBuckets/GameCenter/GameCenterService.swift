import Combine
import Foundation

/// The achievement policy layer between local progress and GameKit.
///
/// - Local progress is authoritative. Game Center is a mirror.
/// - Reporting is idempotent: each id is sent once per service lifetime. Game
///   Center itself also ignores a repeated completed achievement.
/// - Reporting never blocks a completion and never throws. A failed or
///   unauthenticated report is simply retried on the next completion.
@MainActor
final class GameCenterService: ObservableObject, GameCenterProviding {
    @Published private(set) var isAuthenticated: Bool

    private let client: GameCenterClient
    private var reported: Set<String> = []
    private var inFlight: Set<String> = []

    init(client: GameCenterClient, isAuthenticated: Bool = false) {
        self.client = client
        self.isAuthenticated = isAuthenticated
    }

    /// Silent authentication. The client never presents the sign-in view at
    /// launch; `present()` is the explicit grown-ups action.
    @discardableResult
    func authenticate() async -> Bool {
        let authenticated = await client.authenticate()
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

    /// The explicit grown-ups action. It presents the system Game Center screen;
    /// when signed out, that screen owns the sign-in flow.
    func present() async {
        await client.presentAchievements()
    }
}
