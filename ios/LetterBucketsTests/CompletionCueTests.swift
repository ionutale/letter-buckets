import XCTest
@testable import LetterBuckets

/// The word-complete cue is shared by taps, drags and both auto-place paths, so
/// its exactly-once guard is the one thing that stops a done card from chiming
/// or speaking twice.
final class CompletionCueTests: XCTestCase {
    func testTheCueFiresOnlyOnTheFirstCompleteObservation() {
        var cue = CompletionCue()

        XCTAssertFalse(cue.shouldFire(isComplete: false))
        XCTAssertTrue(cue.shouldFire(isComplete: true), "The first completion must cue.")
        XCTAssertFalse(cue.shouldFire(isComplete: true), "A second observation must not cue.")
        XCTAssertFalse(cue.shouldFire(isComplete: false))
        XCTAssertFalse(cue.shouldFire(isComplete: true), "The word stays deduped.")
    }

    /// An idle or manual auto-place moves the word from incomplete to complete
    /// without a tap or drag. The observer in the panel sees the same transition,
    /// so the cue fires exactly once there too.
    func testAnAutoPlaceCompletionCuesOnce() {
        var cue = CompletionCue()

        XCTAssertFalse(cue.shouldFire(isComplete: false), "The word starts incomplete.")
        XCTAssertTrue(cue.shouldFire(isComplete: true), "The auto-placed word must cue.")
        XCTAssertFalse(cue.shouldFire(isComplete: true), "No second chime or voice.")
    }

    /// A done bucket reopened for review opens solved. The panel never observes a
    /// false → true transition, and a guard call for the solved state still
    /// fires at most once.
    func testAReopenedSolvedWordDoesNotFireRepeatedly() {
        var cue = CompletionCue()

        XCTAssertTrue(cue.shouldFire(isComplete: true))
        XCTAssertFalse(cue.shouldFire(isComplete: true))
    }
}
