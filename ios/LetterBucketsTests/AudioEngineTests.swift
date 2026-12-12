import SwiftUI
import XCTest
@testable import LetterBuckets

/// The audio policy layer, exercised through a spy output so no real player,
/// audio session or clip is needed.
@MainActor
final class AudioEngineTests: XCTestCase {
    // MARK: - Spy output

    private final class SpyAudioOutput: AudioOutput {
        var onVoiceEnded: (() -> Void)?
        var onSFXEnded: (() -> Void)?

        var activateCount = 0
        var playMusicCount = 0
        var stopMusicCount = 0
        var duckMusicCount = 0
        var restoreMusicCount = 0
        var stopVoiceCount = 0
        var stopSFXCount = 0
        var playedVoices: [URL] = []
        var playedSFX: [String] = []
        var volumes = Volumes.full
        var voiceEnabled = true
        var backgroundCount = 0
        var foregroundCount = 0

        func activate() { activateCount += 1 }
        func playMusic() { playMusicCount += 1 }
        func stopMusic() { stopMusicCount += 1 }
        func duckMusic() { duckMusicCount += 1 }
        func restoreMusic() { restoreMusicCount += 1 }
        func playVoice(url: URL) { playedVoices.append(url) }
        func stopVoice() { stopVoiceCount += 1 }
        func playSFX(_ name: String) { playedSFX.append(name) }
        func stopSFX() { stopSFXCount += 1 }
        func setVolumes(_ volumes: Volumes) { self.volumes = volumes }
        func setVoiceEnabled(_ enabled: Bool) { voiceEnabled = enabled }
        func handleBackground() { backgroundCount += 1 }
        func handleForeground() { foregroundCount += 1 }
    }

    // MARK: - Fixtures

    private let voiceURL = URL(fileURLWithPath: "/tmp/p1-l01-w1.mp3")

    private let englishWord = WordContent(
        id: "p1-1-0",
        word: "CAT",
        spoken: nil,
        clue: "clues/en/p1/l01-w1.webp",
        audio: ["default": "clips/en/default/p1/l01-w1.mp3"]
    )

    private let italianWord = WordContent(
        id: "p1-1-0",
        word: "GATTO",
        spoken: nil,
        clue: "clues/it/p1/l01-w1.webp",
        audio: [
            "default": "clips/it/default/p1/l01-w1.mp3",
            "marco": "clips/it/marco/p1/l01-w1.mp3",
        ]
    )

    private func makeEngine(
        output: SpyAudioOutput,
        voiceURL: @escaping VoiceURLResolver = { _, _, _, _ in nil }
    ) -> AudioEngine {
        AudioEngine(output: output, voiceURL: voiceURL)
    }

    // MARK: - Music

    func testMusicStartsOnceAndActivatesTheSessionOnFirstPlayback() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        XCTAssertEqual(output.activateCount, 0)
        engine.startMusic()
        engine.startMusic()

        XCTAssertEqual(output.activateCount, 1)
        XCTAssertEqual(output.playMusicCount, 1)
        XCTAssertTrue(engine.isMusicPlaying)

        engine.stopMusic()
        engine.stopMusic()

        XCTAssertEqual(output.stopMusicCount, 1)
        XCTAssertFalse(engine.isMusicPlaying)
    }

    func testMusicDoesNotStartWhileMuted() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        engine.setMuted(true)
        engine.startMusic()

        XCTAssertTrue(engine.isMuted)
        XCTAssertEqual(output.activateCount, 0)
        XCTAssertEqual(output.playMusicCount, 0)
        XCTAssertFalse(engine.isMusicPlaying)

        engine.setMuted(false)
        engine.startMusic()

        XCTAssertEqual(output.playMusicCount, 1)
        XCTAssertEqual(output.activateCount, 1)
    }

    func testMutingStopsPlaybackAndUnmutingRestoresTheMusicThatWasPlaying() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        engine.startMusic()
        engine.setMuted(true)

        XCTAssertFalse(output.voiceEnabled)
        XCTAssertEqual(output.stopMusicCount, 1)
        XCTAssertFalse(engine.isMusicPlaying)

        engine.setMuted(false)

        XCTAssertTrue(output.voiceEnabled)
        XCTAssertEqual(output.playMusicCount, 2)
        XCTAssertTrue(engine.isMusicPlaying)
    }

    func testLaunchMutedStartMusicPlaysOnlyAfterUnmute() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        engine.setMuted(true)
        engine.startMusic()

        XCTAssertEqual(output.playMusicCount, 0)
        XCTAssertEqual(output.activateCount, 0)
        XCTAssertFalse(engine.isMusicPlaying)

        engine.setMuted(false)

        XCTAssertEqual(output.playMusicCount, 1)
        XCTAssertEqual(output.activateCount, 1)
        XCTAssertTrue(engine.isMusicPlaying)
    }

    func testStoppingMusicClearsTheIntentSoUnmuteDoesNotResurrectIt() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        engine.startMusic()
        engine.stopMusic()
        engine.setMuted(true)
        engine.setMuted(false)

        XCTAssertEqual(output.playMusicCount, 1)
        XCTAssertFalse(engine.isMusicPlaying)
    }

    func testMusicRequestedWhileMutedStartsOnForeground() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        engine.setMuted(true)
        engine.startMusic()
        engine.handleScenePhase(.background)
        engine.setMuted(false)

        XCTAssertEqual(output.playMusicCount, 0)

        engine.handleScenePhase(.active)

        XCTAssertEqual(output.playMusicCount, 1)
        XCTAssertTrue(engine.isMusicPlaying)
    }

    // MARK: - Voice

    func testVoiceIsOptionalWhenNoClipResolves() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        engine.playVoice(language: .en, voice: "default", word: englishWord, world: .p1)

        XCTAssertTrue(output.playedVoices.isEmpty)
        XCTAssertEqual(output.activateCount, 0)
        XCTAssertEqual(output.duckMusicCount, 0)
    }

    func testVoiceRespectsTheVoiceToggleAndAZeroVoiceVolume() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output) { _, _, _, _ in self.voiceURL }

        engine.setVoiceEnabled(false)
        engine.playVoice(language: .en, voice: "default", word: englishWord, world: .p1)
        XCTAssertTrue(output.playedVoices.isEmpty)

        engine.setVoiceEnabled(true)
        engine.setVolumes(Volumes(music: 1, voice: 0, sfx: 1))
        engine.playVoice(language: .en, voice: "default", word: englishWord, world: .p1)
        XCTAssertTrue(output.playedVoices.isEmpty)

        engine.setVolumes(.full)
        engine.playVoice(language: .en, voice: "default", word: englishWord, world: .p1)
        XCTAssertEqual(output.playedVoices, [voiceURL])
    }

    func testVoiceResolvesThroughTheInjectedClosure() {
        let output = SpyAudioOutput()
        var resolved: [(AppLanguage, String, String, WorldID)] = []
        let engine = makeEngine(output: output) { language, voice, word, world in
            resolved.append((language, voice, word.id, world))
            return self.voiceURL
        }

        engine.playVoice(language: .it, voice: "marco", word: italianWord, world: .p2)

        XCTAssertEqual(resolved.count, 1)
        XCTAssertEqual(resolved.first?.0, .it)
        XCTAssertEqual(resolved.first?.1, "marco")
        XCTAssertEqual(resolved.first?.2, "p1-1-0")
        XCTAssertEqual(
            resolved.first?.3,
            .p2,
            "The resolver must receive the world so a pack clip is not looked up in the bundle."
        )
        XCTAssertEqual(output.playedVoices, [voiceURL])
    }

    func testVoiceDucksMusicAndRestoresItWhenTheClipEnds() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output) { _, _, _, _ in self.voiceURL }

        engine.startMusic()
        engine.playVoice(language: .en, voice: "default", word: englishWord, world: .p1)

        XCTAssertEqual(output.playedVoices, [voiceURL])
        XCTAssertEqual(output.duckMusicCount, 1)
        XCTAssertEqual(output.restoreMusicCount, 0)

        output.onVoiceEnded?()

        XCTAssertEqual(output.restoreMusicCount, 1)

        // A late second callback must not restore twice.
        output.onVoiceEnded?()
        XCTAssertEqual(output.restoreMusicCount, 1)
    }

    func testReplacingAVoiceKeepsTheMusicDuckedOnceAndRestoresOnlyAtTheEnd() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output) { _, _, _, _ in self.voiceURL }

        engine.startMusic()
        engine.playVoice(language: .en, voice: "default", word: englishWord, world: .p1)
        engine.playVoice(language: .en, voice: "default", word: englishWord, world: .p1)

        XCTAssertEqual(output.playedVoices.count, 2)
        XCTAssertEqual(output.duckMusicCount, 1)
        XCTAssertEqual(output.restoreMusicCount, 0)

        output.onVoiceEnded?()
        XCTAssertEqual(output.restoreMusicCount, 1)
    }

    func testDisabledOutputVoiceStillReportsEndSoTheDuckClears() {
        let output = AVAudioOutput()
        var ended = 0
        output.onVoiceEnded = { ended += 1 }

        output.setVoiceEnabled(false)
        output.playVoice(url: URL(fileURLWithPath: "/tmp/missing-voice.mp3"))

        XCTAssertEqual(ended, 1)
    }

    // MARK: - SFX

    func testSFXRespectsItsToggleAndAZeroSFXVolume() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        engine.playSFX("tile-pick")
        XCTAssertEqual(output.playedSFX, ["tile-pick"])

        engine.setSFXEnabled(false)
        engine.playSFX("tile-place")
        XCTAssertEqual(output.playedSFX, ["tile-pick"])

        engine.setSFXEnabled(true)
        engine.setVolumes(Volumes(music: 1, voice: 1, sfx: 0))
        engine.playSFX("ui-tap")
        XCTAssertEqual(output.playedSFX, ["tile-pick"])
    }

    func testSFXNeverOverlapsAVoice() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output) { _, _, _, _ in self.voiceURL }

        engine.playVoice(language: .en, voice: "default", word: englishWord, world: .p1)
        engine.playSFX("tile-wrong")

        XCTAssertTrue(output.playedSFX.isEmpty)

        engine.stopVoice()
        engine.playSFX("bucket-open")
        XCTAssertEqual(output.playedSFX, ["bucket-open"])

        // Starting a voice stops the effect instead of playing over it.
        engine.playVoice(language: .en, voice: "default", word: englishWord, world: .p1)
        XCTAssertEqual(output.stopSFXCount, 1)
        XCTAssertEqual(output.playedVoices.count, 2)
    }

    func testSFXDucksMusicAndRestoresItWhenTheEffectEnds() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        engine.startMusic()
        engine.playSFX("ui-tap")

        XCTAssertEqual(output.duckMusicCount, 1)
        XCTAssertEqual(output.restoreMusicCount, 0)

        output.onSFXEnded?()

        XCTAssertEqual(output.restoreMusicCount, 1)
    }

    // MARK: - Volumes

    func testVolumeChangesReachTheOutput() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        let values = Volumes(music: 0.2, voice: 0.7, sfx: 0.5)
        engine.setVolumes(values)

        XCTAssertEqual(output.volumes, values)
        XCTAssertEqual(engine.volumes, values)

        engine.setVolumes(Volumes(music: -1, voice: 2, sfx: 0.4))

        XCTAssertEqual(output.volumes, Volumes(music: 0, voice: 1, sfx: 0.4))
    }

    // MARK: - Scene phase

    func testBackgroundPausesMusicAndForegroundResumesOnlyWhenRequestedAndNotStopped() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output)

        // Never started: backgrounding and returning must stay silent.
        engine.handleScenePhase(.background)
        engine.handleScenePhase(.active)
        XCTAssertEqual(output.backgroundCount, 1)
        XCTAssertEqual(output.foregroundCount, 1)
        XCTAssertEqual(output.playMusicCount, 0)

        engine.startMusic()
        engine.handleScenePhase(.background)
        engine.handleScenePhase(.inactive)

        // Both background and inactive suspend once.
        XCTAssertEqual(output.backgroundCount, 2)
        XCTAssertFalse(engine.isMusicPlaying)

        engine.handleScenePhase(.active)

        XCTAssertEqual(output.foregroundCount, 2)
        XCTAssertEqual(output.playMusicCount, 2)
        XCTAssertTrue(engine.isMusicPlaying)

        // A player stop disarms the resume.
        engine.stopMusic()
        engine.handleScenePhase(.background)
        engine.handleScenePhase(.active)

        XCTAssertEqual(output.playMusicCount, 2)
        XCTAssertFalse(engine.isMusicPlaying)
    }

    func testBackgroundStopsVoiceAndRestoresMusic() {
        let output = SpyAudioOutput()
        let engine = makeEngine(output: output) { _, _, _, _ in self.voiceURL }

        engine.startMusic()
        engine.playVoice(language: .en, voice: "default", word: englishWord, world: .p1)
        engine.handleScenePhase(.background)

        XCTAssertEqual(output.stopVoiceCount, 1)
        XCTAssertEqual(output.restoreMusicCount, 1)
        XCTAssertFalse(engine.isMusicPlaying)

        engine.handleScenePhase(.active)

        XCTAssertEqual(output.playMusicCount, 2)
        XCTAssertTrue(engine.isMusicPlaying)
    }
}
