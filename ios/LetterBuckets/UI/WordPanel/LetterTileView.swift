import SwiftUI

/// One letter square. The same shape serves the word row's fixed letters and
/// the tray's draggable tiles so the two never drift apart.
///
/// It is presentation only: the tray supplies the gesture and the panel supplies
/// the accessibility identifier and label.
struct LetterTileView: View {
    let letter: String
    var selected = false
    var revealed = false
    var hinted = false
    /// A wrong drop shoves the tile home. It is a short offset, not a shake.
    var bounced = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .fill(revealed ? Theme.paperDeep : Theme.paper)

            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .strokeBorder(borderColor, lineWidth: selected || hinted ? 3 : 2)

            Text(letter)
                .font(.tileNunito(28, weight: .black))
                .foregroundStyle(Theme.ink)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
        }
        .aspectRatio(1, contentMode: .fit)
        .shadow(
            color: Theme.ink.opacity(selected || hinted ? 0.20 : 0.10),
            radius: selected || hinted ? 5 : 2,
            x: 0,
            y: selected || hinted ? 4 : 2
        )
        .scaleEffect(selected || hinted ? 1.04 : 1)
        .offset(y: bounced && !reduceMotion ? 5 : 0)
        .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.6), value: selected)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.45), value: hinted)
        .animation(reduceMotion ? nil : .spring(response: 0.2, dampingFraction: 0.4), value: bounced)
    }

    private var borderColor: Color {
        if selected { return Theme.ochre }
        if hinted { return Theme.gold }
        return Theme.border
    }
}
