import Combine
import Foundation
import SwiftUI

/// Resolves a word's clip for a language, narrator and world.
///
/// The engine never builds a clip path itself: the app injects a resolver that
/// looks the narrator key up in `WordContent.audio` and maps the
/// export-relative path to a bundled world-1 file or a downloaded world 2–3
/// pack file. Returning `nil` is silent.
typealias VoiceURLResolver = (AppLanguage, String, WordContent, WorldID) -> URL?

/// The mechanism seam for audio playback.
///
/// `AVAudioOutput` implements it with `AVAudioPlayer`; tests use a spy. The
/// engine owns mute, volume, toggle, ducking and scene-phase policy, so an
/// output only has to start, stop and mix the channels it is given.
@MainActor
protocol AudioOutput: AnyObject {
    /// Called when the current voice clip ends, fails, or is stopped by the
    /// output itself (an interruption, for example). The engine restores music.
    var onVoiceEnded: (() -> Void)? { get set }
    /// Called once for every SFX clip that finishes or fails to start.
    var onSFXEnded: (() -> Void)? { get set }

    func activate()
    func playMusic()
    func stopMusic()
    func duckMusic()
    func restoreMusic()
    func playVoice(url: URL)
    func stopVoice()
    func playSFX(_ name: String)
    func stopSFX()
    func setVolumes(_ volumes: Volumes)
    func setVoiceEnabled(_ enabled: Bool)
    func handleBackground()
    func handleForeground()
}

/// The game's audio policy: mute, three volumes, the voice/SFX toggles,
/// ducking, deduplication and scene-phase handling.
///
/// Playback itself belongs to the injected `AudioOutput`, which keeps the
/// engine asset-agnostic. A missing clip or an unavailable narrator is silent;
/// audio never blocks play.
@MainActor
final class AudioEngine: ObservableObject {
    @Published private(set) var isMuted = false
    @Published private(set) var isMusicPlaying = false
    @Published private(set) var volumes = Volumes.full
    @Published private(set) var isVoiceEnabled = true
    @Published private(set) var isSFXEnabled = true

    private let output: AudioOutput
    private let voiceURL: VoiceURLResolver

    private var musicRequested = false
    private var isSuspended = false
    private var voiceActive = false
    private var activeSFX = 0
    private var ducked = false

    init(output: AudioOutput, voiceURL: @escaping VoiceURLResolver) {
        self.output = output
        self.voiceURL = voiceURL
        output.onVoiceEnded = { [weak self] in self?.voiceDidEnd() }
        output.onSFXEnded = { [weak self] in self?.sfxDidEnd() }
    }

    // MARK: - Music

    /// Records the intent to have music and starts the loop when possible.
    /// Intent survives mute and suspension; unmuting or foregrounding resumes
    /// it, while `stopMusic()` clears it for good.
    func startMusic() {
        musicRequested = true
        guard !isMuted, !isSuspended, !isMusicPlaying else { return }
        output.activate()
        output.playMusic()
        isMusicPlaying = true
    }

    func stopMusic() {
        musicRequested = false
        guard isMusicPlaying else { return }
        output.stopMusic()
        isMusicPlaying = false
    }

    // MARK: - Voice

    /// Plays one word's clip from the given world. The resolver returns `nil`
    /// for a narrator whose clip is not available yet, which is a silent no-op.
    func playVoice(language: AppLanguage, voice: String, word: WordContent, world: WorldID) {
        guard !isMuted, isVoiceEnabled, volumes.voice > 0 else { return }
        guard let url = voiceURL(language, voice, word, world) else { return }

        output.activate()

        // A voice and an effect never overlap: the voice wins.
        if activeSFX > 0 {
            activeSFX = 0
            output.stopSFX()
        }

        if voiceActive {
            // Replacing a clip keeps the music ducked; only the last end
            // restores it.
            output.stopVoice()
        } else {
            ducked = true
            output.duckMusic()
        }

        voiceActive = true
        output.playVoice(url: url)
    }

    func stopVoice() {
        guard voiceActive else { return }
        voiceActive = false
        output.stopVoice()
        restoreDuckIfIdle()
    }

    // MARK: - SFX

    /// Plays a named effect (`tile-pick`, `tile-place`, `tile-wrong`,
    /// `ui-tap`, `bucket-open`, `word-complete`, `level-complete`). Suppressed
    /// while a voice is playing.
    func playSFX(_ name: String) {
        guard !isMuted, isSFXEnabled, volumes.sfx > 0, !voiceActive else { return }

        output.activate()
        if !ducked {
            ducked = true
            output.duckMusic()
        }
        activeSFX += 1
        output.playSFX(name)
    }

    func stopSFX() {
        guard activeSFX > 0 else { return }
        activeSFX = 0
        output.stopSFX()
        restoreDuckIfIdle()
    }

    // MARK: - Toggles and volumes

    func setMuted(_ muted: Bool) {
        guard isMuted != muted else { return }
        isMuted = muted
        output.setVoiceEnabled(!muted && isVoiceEnabled)

        if muted {
            if ducked {
                ducked = false
                output.restoreMusic()
            }
            voiceActive = false
            activeSFX = 0
            output.stopVoice()
            output.stopSFX()
            output.stopMusic()
            isMusicPlaying = false
            return
        }

        if musicRequested, !isSuspended {
            startMusic()
        }
    }

    func setVolumes(_ volumes: Volumes) {
        self.volumes = volumes.clamped()
        output.setVolumes(self.volumes)
    }

    func setVoiceEnabled(_ enabled: Bool) {
        isVoiceEnabled = enabled
        output.setVoiceEnabled(enabled && !isMuted)
        guard !enabled, voiceActive else { return }
        voiceActive = false
        output.stopVoice()
        restoreDuckIfIdle()
    }

    func setSFXEnabled(_ enabled: Bool) {
        isSFXEnabled = enabled
        guard !enabled, activeSFX > 0 else { return }
        activeSFX = 0
        output.stopSFX()
        restoreDuckIfIdle()
    }

    // MARK: - Scene phase

    /// Pauses music on `inactive`/`background` and resumes the requested loop
    /// on `active`. Voice and effects stop, so nothing overlaps when the app
    /// comes back.
    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            guard isSuspended else { return }
            isSuspended = false
            output.handleForeground()
            if musicRequested {
                startMusic()
            }
        case .inactive, .background:
            guard !isSuspended else { return }
            suspend()
        @unknown default:
            break
        }
    }

    private func suspend() {
        isSuspended = true
        voiceActive = false
        activeSFX = 0
        output.stopVoice()
        output.stopSFX()
        output.handleBackground()
        isMusicPlaying = false
        if ducked {
            ducked = false
            output.restoreMusic()
        }
    }

    // MARK: - Playback callbacks

    private func voiceDidEnd() {
        guard voiceActive else { return }
        voiceActive = false
        restoreDuckIfIdle()
    }

    private func sfxDidEnd() {
        guard activeSFX > 0 else { return }
        activeSFX -= 1
        restoreDuckIfIdle()
    }

    private func restoreDuckIfIdle() {
        guard ducked, !voiceActive, activeSFX == 0 else { return }
        ducked = false
        output.restoreMusic()
    }
}
