import AVFoundation
import Foundation

/// The `AVAudioPlayer` implementation of ``AudioOutput``.
///
/// One looping music player, one reusable voice player and a pool of at most
/// four simultaneous effects. Clip locations come from an injected resolver,
/// so the same output serves bundled world 1 and downloaded packs later.
@MainActor
final class AVAudioOutput: NSObject, AudioOutput {
    /// Maps an export-relative asset path (for example
    /// `audio/sfx/ui-tap.mp3`) to a local file URL. `nil` is silent.
    typealias ClipURLResolver = (String) -> URL?

    /// The web mix levels, kept so the native game sounds the same.
    private enum Level {
        static let music: Float = 0.16
        static let duckedMusic: Float = 0.04
        static let voice: Float = 0.9
        static let sfx: Float = 0.55
        static let sfxPoolSize = 4
    }

    var onVoiceEnded: (() -> Void)?
    var onSFXEnded: (() -> Void)?

    private let clipURL: ClipURLResolver
    private let session: AudioSession

    private var volumes = Volumes.full
    private var voiceEnabled = true
    private var ducked = false
    private var musicWanted = false
    private var resumeMusicWhenPossible = false

    private var musicPlayer: AVAudioPlayer?
    private var voicePlayer: AVAudioPlayer?
    private var sfxPlayers: [AVAudioPlayer] = []

    init(clipURL: @escaping ClipURLResolver = { _ in nil }) {
        self.clipURL = clipURL
        self.session = AudioSession()
        super.init()

        session.onEvent = { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handle(event)
            }
        }
    }

    // MARK: - Session

    func activate() {
        session.activate()
        // Any interaction is also a chance to recover the loop after an
        // interruption or a headphone unplug left it paused.
        resumeMusicIfNeeded()
    }

    // MARK: - Music

    func playMusic() {
        session.activate()
        musicWanted = true
        guard let player = musicPlayer ?? makeMusicPlayer() else { return }
        if !player.isPlaying {
            player.play()
        }
    }

    func stopMusic() {
        musicWanted = false
        resumeMusicWhenPossible = false
        musicPlayer?.stop()
        musicPlayer?.currentTime = 0
    }

    func duckMusic() {
        guard !ducked else { return }
        ducked = true
        applyMusicVolume()
    }

    func restoreMusic() {
        guard ducked else { return }
        ducked = false
        applyMusicVolume()
        // A resume deferred while ducked (an interruption or a route return
        // during a voice clip) is drained here, once the mix is audible again.
        resumeMusicIfNeeded()
    }

    // MARK: - Voice

    func playVoice(url: URL) {
        guard voiceEnabled else {
            // The engine already set its voice state and ducked the music.
            // Report the end so it can clear the duck instead of staying quiet.
            onVoiceEnded?()
            return
        }
        session.activate()
        stopVoice(notify: false)

        guard let player = try? AVAudioPlayer(contentsOf: url) else {
            onVoiceEnded?()
            return
        }
        player.delegate = self
        player.volume = Level.voice * Float(volumes.voice)
        player.prepareToPlay()
        voicePlayer = player
        if !player.play() {
            voicePlayer = nil
            onVoiceEnded?()
        }
    }

    func stopVoice() {
        stopVoice(notify: false)
    }

    // MARK: - SFX

    func playSFX(_ name: String) {
        guard let url = clipURL("audio/sfx/\(name).mp3") else {
            onSFXEnded?()
            return
        }
        session.activate()
        guard let player = try? AVAudioPlayer(contentsOf: url) else {
            onSFXEnded?()
            return
        }
        player.delegate = self
        player.volume = Level.sfx * Float(volumes.sfx)
        player.prepareToPlay()

        if sfxPlayers.count >= Level.sfxPoolSize {
            // Evict the oldest effect in the pool. Stop and account for it here
            // so a pending finish callback cannot double-count.
            let evicted = sfxPlayers.removeFirst()
            evicted.stop()
            onSFXEnded?()
        }
        sfxPlayers.append(player)

        if !player.play() {
            sfxPlayers.removeAll { $0 === player }
            onSFXEnded?()
        }
    }

    func stopSFX() {
        stopSFX(notify: false)
    }

    // MARK: - Mixing

    func setVolumes(_ volumes: Volumes) {
        self.volumes = volumes.clamped()
        applyMusicVolume()
        voicePlayer?.volume = Level.voice * Float(self.volumes.voice)
        for player in sfxPlayers {
            player.volume = Level.sfx * Float(self.volumes.sfx)
        }
    }

    func setVoiceEnabled(_ enabled: Bool) {
        voiceEnabled = enabled
        if !enabled {
            stopVoice(notify: false)
        }
    }

    // MARK: - App lifecycle

    func handleBackground() {
        resumeMusicWhenPossible = musicWanted && (musicPlayer?.isPlaying == true)
        musicPlayer?.pause()
        ducked = false
        applyMusicVolume()
        stopVoice(notify: false)
        stopSFX(notify: false)
    }

    func handleForeground() {
        session.activate()
        resumeMusicIfNeeded()
    }

    // MARK: - Session events

    private func handle(_ event: AudioSession.Event) {
        switch event {
        case .interruptionBegan:
            pauseForSystemEvent()
        case let .interruptionEnded(shouldResume):
            guard shouldResume else { return }
            session.activate()
            resumeMusicIfNeeded()
        case let .routeChanged(oldDeviceUnavailable):
            if oldDeviceUnavailable {
                // Headphones left: stay quiet instead of blasting the speaker.
                pauseForSystemEvent()
            } else {
                session.activate()
                resumeMusicIfNeeded()
            }
        }
    }

    /// Pauses the loop and stops voice/effects, telling the engine so it can
    /// clear its duck and voice state.
    private func pauseForSystemEvent() {
        resumeMusicWhenPossible = musicWanted && (musicPlayer?.isPlaying == true)
        musicPlayer?.pause()
        ducked = false
        applyMusicVolume()
        stopVoice(notify: true)
        stopSFX(notify: true)
    }

    private func resumeMusicIfNeeded() {
        // Keep the intent armed while a duck is active: the duck's restore path
        // calls back here. Clearing it early would strand a paused loop.
        guard resumeMusicWhenPossible, musicWanted, !ducked else { return }
        resumeMusicWhenPossible = false
        guard let player = musicPlayer else { return }
        if !player.isPlaying {
            player.play()
        }
    }

    // MARK: - Players

    private func makeMusicPlayer() -> AVAudioPlayer? {
        guard
            let url = clipURL("audio/music/loop.mp3"),
            let player = try? AVAudioPlayer(contentsOf: url)
        else { return nil }
        player.numberOfLoops = -1
        player.volume = musicVolume
        player.prepareToPlay()
        musicPlayer = player
        return player
    }

    private var musicVolume: Float {
        let level = ducked ? Level.duckedMusic : Level.music
        return level * Float(volumes.music)
    }

    private func applyMusicVolume() {
        musicPlayer?.volume = musicVolume
    }

    private func stopVoice(notify: Bool) {
        guard voicePlayer != nil else { return }
        voicePlayer?.stop()
        voicePlayer = nil
        if notify {
            onVoiceEnded?()
        }
    }

    private func stopSFX(notify: Bool) {
        let count = sfxPlayers.count
        for player in sfxPlayers {
            player.stop()
        }
        sfxPlayers.removeAll()
        if notify {
            for _ in 0..<count {
                onSFXEnded?()
            }
        }
    }

    private func playerDidFinish(_ player: AVAudioPlayer) {
        if player === voicePlayer {
            voicePlayer = nil
            onVoiceEnded?()
            return
        }
        guard let index = sfxPlayers.firstIndex(where: { $0 === player }) else { return }
        sfxPlayers.remove(at: index)
        onSFXEnded?()
    }
}

// MARK: - AVAudioPlayerDelegate

extension AVAudioOutput: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(
        _ player: AVAudioPlayer,
        successfully flag: Bool
    ) {
        Task { @MainActor [weak self] in
            self?.playerDidFinish(player)
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(
        _ player: AVAudioPlayer,
        error: Error?
    ) {
        Task { @MainActor [weak self] in
            self?.playerDidFinish(player)
        }
    }
}
