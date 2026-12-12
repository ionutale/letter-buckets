import SwiftUI

/// The tray of unused letters.
///
/// One row is centred when it fits; a four-gap word with two decoys on a 320 pt
/// screen falls back to an adaptive grid instead of shrinking a tile below the
/// 44 pt touch target. The panel owns selection, the drag threshold and the
/// drop targets; the tray only forwards gestures.
struct TrayView: View {
    let tiles: [Tile]
    let selectedID: String?
    let hintedID: String?
    let bouncedID: String?
    let coordinateSpace: String

    var onSelect: (Tile) -> Void
    var onDragChanged: (Tile, DragGesture.Value) -> Void
    var onDragEnded: (Tile, DragGesture.Value) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 44, maximum: 56), spacing: Theme.space2)
    ]

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.space2) {
                ForEach(tiles) { tile in
                    tileView(tile)
                        .frame(width: 52, height: 52)
                }
            }

            LazyVGrid(columns: columns, spacing: Theme.space2) {
                ForEach(tiles) { tile in
                    tileView(tile)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
        .padding(Theme.space3)
        .frame(maxWidth: .infinity)
        .background(
            Theme.paperDeep.opacity(0.7),
            in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Letter tiles"))
    }

    private func tileView(_ tile: Tile) -> some View {
        LetterTileView(
            letter: tile.letter,
            selected: selectedID == tile.id,
            hinted: hintedID == tile.id,
            bounced: bouncedID == tile.id
        )
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("wordPanel.tile.\(tile.id)")
        .accessibilityLabel(String(localized: "Letter \(tile.letter)"))
        .accessibilityValue(
            hintedID == tile.id
                ? String(localized: "Hint")
                : (selectedID == tile.id ? String(localized: "Selected") : "")
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onSelect(tile) }
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(coordinateSpace))
                .onChanged { onDragChanged(tile, $0) }
                .onEnded { onDragEnded(tile, $0) }
        )
    }
}
