import Foundation

/// Guards the word-complete cue so a word is announced and played exactly once,
/// whichever path placed its last letter: a tap, a drag, or the idle/manual
/// auto-place. The word panel feeds it `session.word?.isComplete`; a reviewed
/// word opens already complete and never produces a transition, so reopening a
/// done bucket stays quiet.
struct CompletionCue: Equatable {
    private(set) var hasFired = false

    /// True only on the first call that sees a completed word. Later calls for
    /// the same completed word return false.
    mutating func shouldFire(isComplete: Bool) -> Bool {
        guard isComplete, !hasFired else { return false }
        hasFired = true
        return true
    }
}
