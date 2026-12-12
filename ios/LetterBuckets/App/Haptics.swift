import UIKit

/// One recognizable moment the game can answer with a tap of the phone.
///
/// The policy names the moment, not the generator style, so a spy can assert
/// the wiring without UIKit and the shipping implementation can change feel
/// later.
enum HapticEvent: Equatable {
    case tilePlaced
    case wrongPlacement
    case levelComplete
}

/// The haptics seam. `Haptics` is the shipping implementation; tests inject a
/// recorder.
@MainActor
protocol HapticsProviding: AnyObject {
    func play(_ event: HapticEvent)
}

/// The native feedback: a light impact for a correct placement, a soft one for
/// a wrong letter and the success notification when a level is complete.
/// Reduce Motion does not suppress haptics; they are not motion.
@MainActor
final class Haptics: HapticsProviding {
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let notification = UINotificationFeedbackGenerator()

    func play(_ event: HapticEvent) {
        switch event {
        case .tilePlaced:
            light.prepare()
            light.impactOccurred()
        case .wrongPlacement:
            soft.prepare()
            soft.impactOccurred()
        case .levelComplete:
            notification.prepare()
            notification.notificationOccurred(.success)
        }
    }
}
