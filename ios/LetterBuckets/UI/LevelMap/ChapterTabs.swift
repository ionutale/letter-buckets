import SwiftUI

/// The five chapter tabs above the level grid: emblem, localized name and a
/// stamp once the chapter is finished. The selected tab is the only one that
/// shows the grid, so it carries the ochre inset border and the selected trait.
struct ChapterTabs: View {
    let world: WorldID
    /// Five localized names, index 0 = chapter 1.
    let names: [String]
    let stamps: [Int]
    let selected: Int
    var onSelect: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Theme.space2) {
                    ForEach(1...ProgressRules.chapterCount, id: \.self) { chapter in
                        tab(chapter)
                            .id(chapter)
                    }
                }
                .padding(.vertical, 2)
            }
            // The map can open on any chapter; chapters 4–5 start off the right
            // edge on a phone-width row. Keep the selected tab on screen so the
            // child can see (and tap) the chapter whose levels are showing.
            .onAppear {
                proxy.scrollTo(selected, anchor: .center)
            }
            .onChange(of: selected) { _, chapter in
                // Snap rather than animate: the grid changes at the same time,
                // and an in-flight scroll makes the next tab tap hit a moving
                // target.
                proxy.scrollTo(chapter, anchor: .center)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L10n.string("chapters"))
    }

    private func tab(_ chapter: Int) -> some View {
        let isSelected = chapter == selected
        let isStamped = stamps.contains(chapter)
        let name = names.indices.contains(chapter - 1)
            ? names[chapter - 1]
            : L10n.format("chapter_n", chapter)

        return Button {
            onSelect(chapter)
        } label: {
            VStack(spacing: 3) {
                Image(ChapterStyle.assetName(for: world, chapter: chapter))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .accessibilityHidden(true)

                Text(name)
                    .font(.nunito(11, weight: .heavy))
                    .foregroundStyle(isSelected ? Theme.ink : Theme.inkSoft)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: 88)
            }
            .frame(width: 88)
            .frame(minHeight: 76)
            .padding(.vertical, Theme.space1)
            .background(
                isSelected ? Theme.paper : Theme.paperDeep,
                in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .strokeBorder(
                        isSelected ? Theme.ochre : Theme.border,
                        lineWidth: isSelected ? 2.5 : 2
                    )
            )
            .overlay(alignment: .topTrailing) {
                if isStamped {
                    Image(systemName: "star.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Theme.gold)
                        .padding(6)
                }
            }
            .shadow(
                color: Theme.ink.opacity(isSelected ? 0.12 : 0),
                radius: 6,
                x: 0,
                y: 3
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("map.chapter.\(chapter)")
        .accessibilityLabel(
            isStamped
                ? L10n.format("chapterTabStamped", chapter, name)
                : L10n.format("chapterTab", chapter, name)
        )
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
