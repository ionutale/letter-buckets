import UIKit
import GameKit

/// The thin GameKit boundary. The service owns all policy (idempotence,
/// best-language totals, failure tolerance); a client only talks to Game Center.
///
/// `report` is throwing so a real GameKit failure reaches the service, which is
/// where it is swallowed. The service's own API never throws.
@MainActor
protocol GameCenterClient: AnyObject {
    /// The player's current sign-in state, kept fresh by the client's persistent
    /// `GKLocalPlayer.authenticateHandler`.
    var isAuthenticated: Bool { get }

    /// Called on every later GameKit authentication transition, for the client's
    /// lifetime. The service uses this to update its observable state after an
    /// in-app sign-in.
    var onAuthenticationChanged: (@MainActor (Bool) -> Void)? { get set }

    /// Silent by default. With `presentSignIn`, presents the sign-in view when
    /// GameKit offers one (or the system Game Center screen when it does not).
    /// Never presents the achievements screen implicitly.
    func authenticate(presentSignIn: Bool) async -> Bool

    /// Reports completed achievements (percent complete 100).
    func report(_ ids: [String]) async throws

    /// Presents the system Game Center achievements screen.
    func presentAchievements() async
}

/// The shipping client: `GKLocalPlayer` and `GKAchievement`.
///
/// The authentication handler is installed once for the client's lifetime and
/// processes **every** GameKit callback. It is never latched off after the first
/// attempt, so a sign-in that happens later (for example through the system
/// screen) updates `isAuthenticated` and `onAuthenticationChanged`.
///
/// At launch the handler's sign-in view controller is deliberately ignored:
/// authentication is silent. Only `authenticate(presentSignIn: true)` — reached
/// from the grown-ups Connect button — presents it.
@MainActor
final class GameKitGameCenterClient: GameCenterClient {
    typealias AuthenticationHandler = (UIViewController?, Error?) -> Void

    private let currentAuthentication: () -> Bool
    private let presentController: @MainActor (UIViewController) -> Void
    private let presentationDelegate = GameCenterPresentationDelegate()

    private(set) var isAuthenticated: Bool
    var onAuthenticationChanged: (@MainActor (Bool) -> Void)?

    private var hasReceivedAuthentication = false
    private var signInController: UIViewController?
    private var waiters: [CheckedContinuation<Bool, Never>] = []

    init(
        currentAuthentication: @escaping () -> Bool = {
            GKLocalPlayer.local.isAuthenticated
        },
        installHandler: (@escaping AuthenticationHandler) -> Void = { handler in
            GKLocalPlayer.local.authenticateHandler = handler
        },
        present: @escaping @MainActor (UIViewController) -> Void = {
            GameKitGameCenterClient.presentSystem($0)
        }
    ) {
        self.currentAuthentication = currentAuthentication
        self.presentController = present
        self.isAuthenticated = currentAuthentication()
        self.hasReceivedAuthentication = self.isAuthenticated

        installHandler { [weak self] viewController, _ in
            guard let self else { return }
            if Thread.isMainThread {
                MainActor.assumeIsolated {
                    self.handleAuthentication(viewController: viewController)
                }
            } else {
                Task { @MainActor [weak self] in
                    self?.handleAuthentication(viewController: viewController)
                }
            }
        }
    }

    // MARK: - Authentication

    func authenticate(presentSignIn: Bool) async -> Bool {
        if isAuthenticated {
            return true
        }

        if presentSignIn {
            if let controller = signInController {
                signInController = nil
                presentController(controller)
            } else {
                // No sign-in view was offered (or it was already used): the
                // system achievements screen owns the sign-in prompt.
                await presentAchievements()
            }
            return isAuthenticated
        }

        if hasReceivedAuthentication {
            return false
        }

        return await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    /// The one place every GameKit auth callback lands. It refreshes the state,
    /// stores the sign-in view for the explicit action and resolves the initial
    /// silent await. It stays installed forever.
    private func handleAuthentication(viewController: UIViewController?) {
        let authenticated = currentAuthentication()
        hasReceivedAuthentication = true
        signInController = authenticated ? nil : viewController

        if isAuthenticated != authenticated {
            isAuthenticated = authenticated
            onAuthenticationChanged?(authenticated)
        }

        let pending = waiters
        waiters.removeAll()
        for continuation in pending {
            continuation.resume(returning: authenticated)
        }
    }

    // MARK: - Reporting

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

    // MARK: - Presentation

    func presentAchievements() async {
        let controller = GKGameCenterViewController(state: .achievements)
        controller.gameCenterDelegate = presentationDelegate
        presentController(controller)
    }

    static func presentSystem(_ controller: UIViewController) {
        guard let presenter = topViewController() else { return }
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
