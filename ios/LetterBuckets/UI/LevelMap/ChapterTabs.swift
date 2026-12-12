import SwiftUI

/// The five chapter tabs above the level grid: emblem, localized name and a
/// stamp once the chapter is finished. The selected tab is the only one that
/// shows the grid, so it carries the ochre inset border and the selected trait.
struct ChapterTabs: View {
    /// Five localized names, index 0 = chapter 1.
    let names: [String]
    let stamps: [Int]
    let selected: Int
    var onSelect: (Int) -> Void

    private static let symbols = [
        "house.fill",
        "carrot.fill",
        "building.2.fill",
        "leaf.fill",
        "globe.europe.africa.fill"
    ]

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
        .accessibilityLabel(String(localized: "Chapters"))
    }

    private func tab(_ chapter: Int) -> some View {
        let isSelected = chapter == selected
        let isStamped = stamps.contains(chapter)
        let name = names.indices.contains(chapter - 1)
            ? names[chapter - 1]
            : String(localized: "Chapter \(chapter)")

        return Button {
            onSelect(chapter)
        } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol(for: chapter))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(isSelected ? Theme.ochre : Theme.inkSoft)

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
            String(localized: "Chapter \(chapter), \(name)\(isStamped ? ", stamped" : "")")
        )
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func symbol(for chapter: Int) -> String {
        Self.symbols.indices.contains(chapter - 1)
            ? Self.symbols[chapter - 1]
            : "book.fill"
    }
}
