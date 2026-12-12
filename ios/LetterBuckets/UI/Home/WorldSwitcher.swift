import SwiftUI

/// Three worlds in one capsule. A locked world keeps its button in the row but
/// explains why it is dimmed; an unlocked world that still needs its pack shows
/// a download state instead of pretending it can be played.
struct WorldSwitcher: View {
    let activeWorld: WorldID
    let availability: (WorldID) -> WorldAvailability
    var onSelect: (WorldID) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(WorldID.allCases) { world in
                worldButton(world)
            }
        }
        .padding(3)
        .background(Theme.paperDeep, in: Capsule())
        .overlay(Capsule().strokeBorder(Theme.border, lineWidth: 1))
        .accessibilityElement(children: .contain)
    }

    private func worldButton(_ world: WorldID) -> some View {
        let state = availability(world)
        let isActive = world == activeWorld && !state.isLocked

        return Button {
            guard !state.isLocked else { return }
            onSelect(world)
        } label: {
            HStack(spacing: 4) {
                if state.isLocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11, weight: .bold))
                }
                Text(world.displayName)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .font(.nunito(12, weight: .heavy))
            .foregroundStyle(isActive ? Theme.ink : Theme.inkSoft.opacity(state.isLocked ? 0.55 : 0.9))
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 6)
            .background(isActive ? Theme.paper : Color.clear, in: Capsule())
            .overlay(
                Capsule().strokeBorder(isActive ? Theme.border : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.world.\(world.rawValue)")
        .accessibilityLabel(label(for: world, state: state))
        .accessibilityValue(state.accessibilityValue)
        .accessibilityHint(state.isLocked ? "Finish the previous world first." : "")
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func label(for world: WorldID, state: WorldAvailability) -> String {
        switch state {
        case .locked:
            "\(world.displayName), Locked"
        case .needsDownload:
            "\(world.displayName), Download needed"
        case let .downloading(progress):
            "\(world.displayName), Downloading \(Int(progress * 100))%"
        case .failed:
            "\(world.displayName), Download failed"
        case .ready:
            world.displayName
        }
    }
}

extension WorldAvailability {
    var isLocked: Bool { self == .locked }

    /// Short spoken state, kept separate from the visual dimming.
    var accessibilityValue: String {
        switch self {
        case .locked: "Locked"
        case .needsDownload: "Download needed"
        case let .downloading(progress): "\(Int(progress * 100)) percent"
        case .failed: "Download failed"
        case .ready: "Ready"
        }
    }
}
