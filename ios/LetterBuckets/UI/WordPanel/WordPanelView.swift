import SwiftUI
import UIKit

/// One word, full screen: close, the word number, the manual hint (with its
/// budget), the hear-word button, the clue, the letter row and the tray.
///
/// Two input paths share one placement rule:
/// - tap a tile, then an empty slot;
/// - drag a tile past a 6-point threshold; a ghost follows the finger and a
///   drop on a slot places it.
///
/// A wrong tile bounces home. A tile that belongs to another empty gap pulses
/// that gap. The panel never auto-closes: a completed word shows a done card
/// with “Back to buckets”, and the idle hint chain keeps running while the
/// panel is on screen (it is paused on dismiss so no word solves behind the
/// level screen).
struct WordPanelView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var session: LevelSession
    let state: WordPanelState

    @State private var selectedTile: String?
    @State private var pulsedSlot: Int?
    @State private var pulsedTile: String?
    @State private var suggestedSlot: Int?
    @State private var bouncedTile: String?
    @State private var drag: TileDrag?
    @State private var slotFrames: [Int: CGRect] = [:]
    @State private var lastHandledHint: HintAction?
    @State private var completionCue = CompletionCue()
    @State private var dismissOffset: CGFloat = 0
    @State private var pulseTask: Task<Void, Never>?
    @State private var suggestionTask: Task<Void, Never>?
    @State private var bounceTask: Task<Void, Never>?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let space = "wordPanel.space"

    var body: some View {
        ZStack(alignment: .top) {
            Theme.paper.ignoresSafeArea()

            if let word = session.word {
                content(for: word)
            } else {
                notReady
            }

            if let drag, drag.moved {
                ghost(for: drag)
            }

            if showCoach {
                CoachMarkView(step: 2, onDismiss: { model.dismissCoach(.panel) })
                    .padding(.horizontal, Theme.space4)
                    .padding(.top, 64)
            }
        }
        .coordinateSpace(name: space)
        .onPreferenceChange(SlotFramesKey.self) { slotFrames = $0 }
        .offset(y: dismissOffset)
        .gesture(dismissGesture)
        .onAppear {
            // Task 11 paused the chain when the bucket opened; the panel is the
            // only place where idle hints may run.
            session.resumeHints()
        }
        .onDisappear {
            pulseTask?.cancel()
            suggestionTask?.cancel()
            bounceTask?.cancel()
            session.pauseHints()
            model.audio.stopVoice()
        }
        .onChange(of: session.lastHint) { _, hint in
            apply(hint)
        }
        .onChange(of: session.word?.isComplete) { _, isComplete in
            // Tap, drag, idle auto-place and manual auto-place all land here.
            // The cue is deduped so the done card never chimes or speaks twice.
            guard
                let isComplete,
                completionCue.shouldFire(isComplete: isComplete)
            else { return }
            announce(L10n.string("word_complete"))
            model.playWordCompletion()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wordPanel")
    }

    // MARK: - Layout

    private func content(for word: PuzzleState) -> some View {
        VStack(spacing: Theme.space4) {
            header

            Spacer(minLength: 0)

            clue(for: word)

            wordRow(for: word)

            Spacer(minLength: 0)

            if word.isComplete {
                doneCard
            } else {
                tray(for: word)
            }
        }
        .padding(.horizontal, Theme.space4)
        .padding(.top, Theme.space2)
        .padding(.bottom, Theme.space4)
        .frame(maxWidth: 520)
    }

    private var header: some View {
        HStack(spacing: Theme.space3) {
            Button(action: { model.closeWordPanel() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.paperDeep, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.border, lineWidth: 2))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("wordPanel.close")
            .accessibilityLabel(L10n.string("close"))

            Text(L10n.format("word_of", state.wordIndex + 1))
                .font(.nunito(15, weight: .heavy))
                .foregroundStyle(Theme.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer(minLength: Theme.space2)

            hintButton

            Button(action: { model.hearWord() }) {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.paperDeep, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.border, lineWidth: 2))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("wordPanel.hear")
            .accessibilityLabel(L10n.string("hear_word"))
        }
    }

    private var hintButton: some View {
        Button(action: requestHint) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.paperDeep, in: Circle())
                    .overlay(Circle().strokeBorder(Theme.border, lineWidth: 2))

                if isHintLimited {
                    Text("\(hintsRemaining)")
                        .font(.nunito(11, weight: .black))
                        .monospacedDigit()
                        .foregroundStyle(Theme.cream)
                        .frame(minWidth: 22, minHeight: 22)
                        .background(Theme.ink, in: Capsule())
                        .offset(x: 4, y: -4)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(isHintDisabled)
        .opacity(isHintDisabled ? 0.45 : 1)
        .accessibilityIdentifier("wordPanel.hint")
        .accessibilityLabel(L10n.string("hint"))
        .accessibilityValue(hintValue)
    }

    private func clue(for word: PuzzleState) -> some View {
        let path = session.content.words.indices.contains(state.wordIndex)
            ? session.content.words[state.wordIndex].clue
            : nil

        return ZStack {
            Theme.paperDeep
            if let path {
                ArtworkImage(url: model.assetURL(for: path), maxPixelSize: 300)
            }
        }
        .frame(width: 96, height: 96)
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .shadow(color: Theme.ink.opacity(0.10), radius: 4, x: 0, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("wordPanel.clue")
        .accessibilityLabel(L10n.string("cluePicture"))
    }

    private func wordRow(for word: PuzzleState) -> some View {
        GeometryReader { proxy in
            let letters = Array(word.spec.word)
            let count = max(1, letters.count)
            let spacing = WordRowLayout.spacing
            let size = WordRowLayout.tileSize(
                forWidth: proxy.size.width,
                letterCount: count
            )

            HStack(spacing: spacing) {
                ForEach(Array(letters.enumerated()), id: \.offset) { index, character in
                    if word.spec.gaps.contains(index) {
                        SlotView(
                            index: index,
                            letter: word.placed[index],
                            totalLetters: letters.count,
                            isPulsing: pulsedSlot == index,
                            isSuggested: suggestedSlot == index,
                            onTap: { tapSlot(index) }
                        )
                        .frame(width: size, height: size)
                        .background(
                            GeometryReader { slotProxy in
                                Color.clear.preference(
                                    key: SlotFramesKey.self,
                                    value: [index: slotProxy.frame(in: .named(space))]
                                )
                            }
                        )
                    } else {
                        LetterTileView(letter: String(character), revealed: true)
                            .frame(width: size, height: size)
                            .accessibilityElement(children: .ignore)
                            .accessibilityIdentifier("wordPanel.word.\(index)")
                            .accessibilityLabel(L10n.format("letter_label", String(character)))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 58)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: pulsedSlot)
    }

    private func tray(for word: PuzzleState) -> some View {
        TrayView(
            tiles: word.remaining,
            selectedID: selectedTile,
            hintedID: pulsedTile,
            bouncedID: bouncedTile,
            coordinateSpace: space,
            onSelect: select,
            onDragChanged: dragChanged,
            onDragEnded: dragEnded
        )
    }

    private var doneCard: some View {
        VStack(spacing: Theme.space3) {
            Text(L10n.string("word_complete"))
                .font(.nunito(24, weight: .black))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)

            Button(action: { model.closeWordPanel() }) {
                Text(L10n.string("back_to_buckets"))
                    .font(.nunito(18, weight: .black))
                    .foregroundStyle(Theme.cream)
                    .padding(.horizontal, Theme.space5)
                    .frame(minHeight: 48)
                    .background(Theme.sage, in: Capsule())
                    .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.12), lineWidth: 2))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("wordPanel.backToBuckets")
        }
        .padding(Theme.space4)
        .frame(maxWidth: .infinity)
        .background(
            Theme.sage.opacity(0.14),
            in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("wordPanel.done")
        .transition(.scale(scale: 0.96).combined(with: .opacity))
        .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.7), value: session.word?.isComplete)
    }

    private var notReady: some View {
        VStack(spacing: Theme.space4) {
            Text(L10n.string("wordNotReady"))
                .font(.nunito(18, weight: .bold))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)

            Button(action: { model.closeWordPanel() }) {
                Text(L10n.string("back_to_buckets"))
                    .font(.nunito(17, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("wordPanel.close")
        }
    }

    private func ghost(for drag: TileDrag) -> some View {
        LetterTileView(letter: drag.letter, selected: true)
            .frame(width: 56, height: 56)
            .rotationEffect(.degrees(-4))
            .position(drag.location)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// A downward swipe closes the panel, alongside the close button. A tile's
    /// own drag gesture stays in charge on the tray; this one only sees drags
    /// that start elsewhere on the paper.
    private var dismissGesture: some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .local)
            .onChanged { value in
                let vertical = value.translation.height
                guard vertical > 0, vertical > abs(value.translation.width) else { return }
                dismissOffset = vertical
            }
            .onEnded { value in
                let vertical = value.translation.height
                let dismisses = vertical > 90 && vertical > abs(value.translation.width)
                if dismisses {
                    model.closeWordPanel()
                } else {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)) {
                        dismissOffset = 0
                    }
                }
            }
    }

    // MARK: - State

    private var showCoach: Bool {
        !model.isCoachStepDone(.panel)
            && session.openIndex != nil
            && !(session.word?.isComplete ?? true)
    }

    private var isHintLimited: Bool { !model.isHintBudgetUnlimited }

    /// A completed word is review-only: no hint can advance it, so the
    /// lightbulb must not invite a press that does nothing.
    private var isHintDisabled: Bool {
        !model.canRequestHint(
            level: session.level,
            isWordComplete: session.word?.isComplete ?? true
        )
    }

    private var hintsRemaining: Int {
        model.hintsRemaining(level: session.level)
    }

    private var hintValue: String {
        isHintLimited
            ? L10n.format("hints_left", hintsRemaining)
            : L10n.string("unlimitedHints")
    }

    // MARK: - Tap and drag

    private func select(_ tile: Tile) {
        session.noteInteraction()
        if selectedTile == tile.id {
            selectedTile = nil
            return
        }
        selectedTile = tile.id
        model.audio.playSFX("tile-pick")
        announce(L10n.format("letter_selected", tile.letter))
    }

    private func tapSlot(_ slot: Int) {
        session.noteInteraction()
        guard let selectedTile else { return }
        attempt(tileID: selectedTile, slot: slot)
    }

    private func dragChanged(_ tile: Tile, _ value: DragGesture.Value) {
        var current: TileDrag
        if let drag, drag.tileID == tile.id {
            current = drag
        } else {
            // A new drag is an interaction: restart the idle hint chain so an
            // automatic pulse never lands mid-gesture.
            session.noteInteraction()
            current = TileDrag(tile: tile)
        }
        current.location = value.location
        if hypot(value.translation.width, value.translation.height) > 6 {
            current.moved = true
            if selectedTile == tile.id { selectedTile = nil }
        }
        drag = current
    }

    private func dragEnded(_ tile: Tile, _ value: DragGesture.Value) {
        guard let current = drag, current.tileID == tile.id else { return }
        let moved = current.moved
            || hypot(value.translation.width, value.translation.height) > 6
        drag = nil

        guard moved else {
            select(tile)
            return
        }

        let drop = value.location
        guard let slot = slotFrames.first(where: { $0.value.contains(drop) })?.key else {
            return
        }
        attempt(tileID: tile.id, slot: slot)
    }

    private func attempt(tileID: String, slot: Int) {
        let outcome = session.place(tileID: tileID, slot: slot)
        selectedTile = nil

        switch outcome {
        case .placed:
            // A completing placement is cued by the completion observer above,
            // so only a mid-word placement plays the small tile cue here.
            if session.word?.isComplete != true {
                model.audio.playSFX("tile-place")
                announce(L10n.string("letter_placed"))
            }

        case let .wrongWord(suggested):
            model.audio.playSFX("tile-wrong")
            bounce(tileID: tileID)
            suggest(slot: suggested)
            announce(L10n.string("try_another"))

        case .wrong:
            model.audio.playSFX("tile-wrong")
            bounce(tileID: tileID)
            announce(L10n.string("try_another"))
        }
    }

    // MARK: - Hints

    private func requestHint() {
        // A lightbulb press is already an interaction inside `requestHint`.
        // Calling `noteInteraction()` first would reset `hintStep` to 0, so the
        // chain could never leave the slot pulse while still spending a hint.
        guard let action = session.requestHint() else { return }
        apply(action)
    }

    /// Shows a hint once per session action. Manual presses apply the returned
    /// action immediately and the `lastHint` observer then sees the same value;
    /// the dedupe keeps that second pass from restarting the ring.
    private func apply(_ hint: HintAction?) {
        guard let hint else {
            lastHandledHint = nil
            return
        }
        guard hint != lastHandledHint else { return }
        lastHandledHint = hint

        switch hint {
        case let .pulseSlot(slot), let .autoPlace(_, slot):
            pulse(slot: slot)
        case let .pulseTile(tileID):
            pulsedSlot = nil
            pulsedTile = tileID
            schedulePulseClear()
        case .locked:
            break
        }
    }

    private func pulse(slot: Int) {
        suggestedSlot = nil
        pulsedTile = nil
        pulsedSlot = slot
        schedulePulseClear()
    }

    private func suggest(slot: Int) {
        suggestedSlot = slot
        suggestionTask?.cancel()
        suggestionTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard !Task.isCancelled else { return }
            suggestedSlot = nil
        }
    }

    /// A short shove for the tile that bounced home.
    private func bounce(tileID: String) {
        bouncedTile = tileID
        bounceTask?.cancel()
        bounceTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled else { return }
            bouncedTile = nil
        }
    }

    private func schedulePulseClear() {
        pulseTask?.cancel()
        pulseTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            guard !Task.isCancelled else { return }
            pulsedSlot = nil
            pulsedTile = nil
        }
    }

    private func announce(_ message: String) {
        UIAccessibility.post(notification: .announcement, argument: message)
    }
}

// MARK: - Drag state

/// The finger's journey from a tray tile. `location` drives the ghost in the
/// panel's coordinate space; `moved` is set once the 6-point threshold trips.
private struct TileDrag: Equatable {
    let tileID: String
    let letter: String
    var location: CGPoint
    var moved = false

    init(tile: Tile) {
        tileID = tile.id
        letter = tile.letter
        location = .zero
    }
}

/// Slot frames in the panel's coordinate space, so a drop is resolved without
/// asking the view hierarchy to hit-test a dragged view.
private struct SlotFramesKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]

    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}
