import UIKit
import GameKit

/// The thin GameKit boundary. The service owns all policy (idempotence,
/// best-language totals, failure tolerance); a client only talks to Game Center.
///
/// `report` is throwing so a real GameKit failure reaches the service, which is
/// where it is swallowed. The service's own API never throws.
protocol GameCenterClient {
    /// Silent authentication. Never presents the sign-in view controller.
    func authenticate() async -> Bool

    /// Reports completed achievements (percent complete 100).
    func report(_ ids: [String]) async throws

    /// Presents the system Game Center screen. If the player is signed out, the
    /// system screen offers the sign-in flow.
    func presentAchievements() async
}

/// The shipping client: `GKLocalPlayer` and `GKAchievement`.
///
/// Authentication is silent by design (R game-center restrictions): the
/// `authenticateHandler` view controller is deliberately ignored at launch, so
/// a signed-out player never sees a modal they did not ask for. The grown-ups
/// area can still present the system Game Center screen explicitly.
@MainActor
final class GameKitGameCenterClient: GameCenterClient {
    private let presentationDelegate = GameCenterPresentationDelegate()

    func authenticate() async -> Bool {
        if GKLocalPlayer.local.isAuthenticated {
            return true
        }

        return await withCheckedContinuation { continuation in
            var resumed = false
            GKLocalPlayer.local.authenticateHandler = { _, _ in
                guard !resumed else { return }
                resumed = true
                continuation.resume(returning: GKLocalPlayer.local.isAuthenticated)
            }
        }
    }

    func report(_ ids: [String]) async throws {
        guard !ids.isEmpty else { return }

        let achievements = ids.map { id -> GKAchievement in
            let achievement = GKAchievement(identifier: id)
            achievement.percentComplete = 100
            achievement.showsCompletionBanner = true
            return achievement
        }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            GKAchievement.report(achievements, withCompletionHandler: { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            })
        }
    }

    func presentAchievements() async {
        guard let presenter = Self.topViewController() else { return }

        let controller = GKGameCenterViewController(state: .achievements)
        controller.gameCenterDelegate = presentationDelegate
        presenter.present(controller, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }

        guard var top = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
        else { return nil }

        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }
}

/// Dismisses the system Game Center screen when the player taps Done.
private final class GameCenterPresentationDelegate: NSObject, GKGameCenterControllerDelegate {
    func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true)
    }
}
