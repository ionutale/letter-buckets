import GameKit
import UIKit
import XCTest
@testable import LetterBuckets

/// The GameKit client's authentication lifecycle without GameKit itself.
///
/// The client takes its auth source, handler installation and presentation as
/// closures, so these tests drive the `authenticateHandler` directly and assert
/// the two review-critical behaviours:
/// - one persistent handler keeps processing callbacks after the first attempt;
/// - the explicit signed-out action presents the sign-in path.
@MainActor
final class GameCenterClientTests: XCTestCase {
    @MainActor
    private final class FakeSource {
        var isAuthenticated = false
        var handler: ((UIViewController?, Error?) -> Void)?

        func deliver(
            authenticated: Bool,
            controller: UIViewController? = nil
        ) {
            isAuthenticated = authenticated
            handler?(controller, nil)
        }
    }

    @MainActor
    private final class Presentations {
        var controllers: [UIViewController] = []
    }

    private func makeClient(
        authenticated: Bool = false
    ) -> (client: GameKitGameCenterClient, source: FakeSource, presented: Presentations) {
        let source = FakeSource()
        source.isAuthenticated = authenticated
        let presented = Presentations()

        let client = GameKitGameCenterClient(
            currentAuthentication: { source.isAuthenticated },
            installHandler: { source.handler = $0 },
            present: { presented.controllers.append($0) }
        )
        return (client, source, presented)
    }

    func testTheHandlerStaysInstalledAndReportsLaterStateChanges() async {
        let (client, source, _) = makeClient()
        var changes: [Bool] = []
        client.onAuthenticationChanged = { changes.append($0) }

        XCTAssertNotNil(source.handler, "The client installs one handler at init.")

        // The first silent authentication resolves from the handler's first
        // callback; the handler then stays installed.
        let initial = Task { await client.authenticate(presentSignIn: false) }
        source.deliver(authenticated: false)
        let initialResult = await initial.value

        XCTAssertFalse(initialResult)
        XCTAssertFalse(client.isAuthenticated)
        XCTAssertEqual(changes, [])

        // A system sign-in later in the same session must reach the client.
        source.deliver(authenticated: true)
        XCTAssertTrue(client.isAuthenticated)
        XCTAssertEqual(changes, [true])

        source.deliver(authenticated: false)
        XCTAssertFalse(client.isAuthenticated)
        XCTAssertEqual(changes, [true, false])
    }

    func testTheSignedOutActionPresentsTheSignInController() async {
        let (client, source, presented) = makeClient()
        let controller = UIViewController()
        source.deliver(authenticated: false, controller: controller)

        let result = await client.authenticate(presentSignIn: true)

        XCTAssertFalse(result)
        XCTAssertEqual(presented.controllers.count, 1)
        XCTAssertTrue(
            presented.controllers.first === controller,
            "The handler's sign-in view controller is the explicit sign-in UI."
        )
    }

    func testTheSignedOutActionFallsBackToTheSystemScreenWithoutAController() async {
        let (client, source, presented) = makeClient()
        source.deliver(authenticated: false, controller: nil)

        let result = await client.authenticate(presentSignIn: true)

        XCTAssertFalse(result)
        XCTAssertEqual(presented.controllers.count, 1)
        XCTAssertTrue(
            presented.controllers.first is GKGameCenterViewController,
            "Without a sign-in controller the system Game Center screen still presents."
        )
    }

    func testSilentAuthenticationNeverPresentsTheSignInController() async {
        let (client, source, presented) = makeClient()
        source.deliver(authenticated: false, controller: UIViewController())

        let result = await client.authenticate(presentSignIn: false)

        XCTAssertFalse(result)
        XCTAssertTrue(
            presented.controllers.isEmpty,
            "Launch authentication must not present the sign-in view."
        )
        XCTAssertNotNil(source.handler, "The handler remains installed for later changes.")
    }

    func testAnAlreadyAuthenticatedClientDoesNotWaitForTheHandler() async {
        let (client, _, presented) = makeClient(authenticated: true)

        let result = await client.authenticate(presentSignIn: false)

        XCTAssertTrue(result)
        XCTAssertTrue(client.isAuthenticated)
        XCTAssertTrue(presented.controllers.isEmpty)
    }
}
