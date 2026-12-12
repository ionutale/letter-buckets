import AVFoundation
import Foundation

/// The app's single `AVAudioSession`: category `.playback`, mode `.default`,
/// activated on the first interaction so the game is audible through the
/// Ring/Silent switch.
///
/// It forwards interruptions and route changes to `onEvent`. Notifications are
/// delivered on the main queue; the owner decides whether to pause or resume.
final class AudioSession {
    enum Event: Equatable {
        case interruptionBegan
        case interruptionEnded(shouldResume: Bool)
        case routeChanged(oldDeviceUnavailable: Bool)
    }

    private let session: AVAudioSession
    private let center: NotificationCenter
    private var tokens: [NSObjectProtocol] = []
    private var configured = false
    private var active = false

    /// Called on the main queue for each session event.
    var onEvent: ((Event) -> Void)?

    init(session: AVAudioSession = .sharedInstance(), center: NotificationCenter = .default) {
        self.session = session
        self.center = center

        tokens = [
            center.addObserver(
                forName: AVAudioSession.interruptionNotification,
                object: session,
                queue: .main
            ) { [weak self] notification in
                self?.handleInterruption(notification)
            },
            center.addObserver(
                forName: AVAudioSession.routeChangeNotification,
                object: session,
                queue: .main
            ) { [weak self] notification in
                self?.handleRouteChange(notification)
            },
        ]
    }

    deinit {
        for token in tokens {
            center.removeObserver(token)
        }
    }

    /// Configures the category once, then activates the session. Safe to call
    /// on every interaction.
    func activate() {
        if !configured {
            do {
                try session.setCategory(.playback, mode: .default, options: [])
                configured = true
            } catch {
                return
            }
        }
        guard !active else { return }
        do {
            try session.setActive(true)
            active = true
        } catch {
            // A call, alarm or another app can refuse activation. Playback
            // stays silent until the next interaction retries.
        }
    }

    func deactivate() {
        guard active else { return }
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        active = false
    }

    // MARK: - Notifications

    private func handleInterruption(_ notification: Notification) {
        guard
            let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
            let type = AVAudioSession.InterruptionType(rawValue: raw)
        else { return }

        switch type {
        case .began:
            active = false
            onEvent?(.interruptionBegan)
        case .ended:
            // The system deactivated the session when the interruption began.
            active = false
            let options = AVAudioSession.InterruptionOptions(
                rawValue: notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            )
            onEvent?(.interruptionEnded(shouldResume: options.contains(.shouldResume)))
        @unknown default:
            break
        }
    }

    private func handleRouteChange(_ notification: Notification) {
        guard
            let raw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
            let reason = AVAudioSession.RouteChangeReason(rawValue: raw)
        else { return }
        onEvent?(.routeChanged(oldDeviceUnavailable: reason == .oldDeviceUnavailable))
    }
}
