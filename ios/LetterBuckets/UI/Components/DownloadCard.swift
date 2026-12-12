import SwiftUI

/// The preparation card for a world whose art and voices are not on the device
/// yet. It is also the "ready" card after a download completes, so the child
/// can open the world without hunting through Settings.
///
/// World 1 never shows this card. The card never starts a download by itself:
/// `onPrimary` is the explicit Download/Try again action.
struct DownloadCard: View {
    let world: WorldID
    let availability: WorldAvailability

    var onPrimary: () -> Void
    var onOpen: () -> Void
    var onDownloadAll: () -> Void
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.space4) {
            header

            VStack(alignment: .leading, spacing: Theme.space2) {
                Text(title)
                    .font(.nunito(22, weight: .black))
                    .foregroundStyle(Theme.ink)

                Text(message)
                    .font(.nunito(15, weight: .semibold))
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }

            switch availability {
            case let .downloading(progress):
                progressBlock(progress)
            case .needsDownload, .failed, .ready:
                EmptyView()
            case .locked:
                EmptyView()
            }

            actions
        }
        .padding(Theme.space5)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .shadow(color: Theme.ink.opacity(0.18), radius: 18, x: 0, y: 8)
        .frame(maxWidth: 420)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.download")
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.space3) {
            Image(systemName: headerSymbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.cream)
                .frame(width: 44, height: 44)
                .background(headerColor, in: Circle())

            Text(world.displayName)
                .font(.nunito(17, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: Theme.space2)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(width: 44, height: 44)
                    .background(Theme.paperDeep, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.download.close")
            .accessibilityLabel(L10n.string("close"))
        }
    }

    private var headerSymbol: String {
        switch availability {
        case .ready: "checkmark"
        case .failed: "arrow.clockwise"
        case .locked: "lock.fill"
        case .needsDownload, .downloading: "arrow.down.circle"
        }
    }

    private var headerColor: Color {
        switch availability {
        case .ready: Theme.sage
        case .failed: Theme.berry
        case .locked, .needsDownload, .downloading: Theme.ochre
        }
    }

    // MARK: - Copy

    private var title: String {
        switch availability {
        case .ready:
            L10n.format("worldReadyTitle", world.displayName)
        case .failed:
            L10n.string("downloadStoppedTitle")
        case .locked:
            L10n.format("worldLockedTitle", world.displayName)
        case .needsDownload, .downloading:
            L10n.format("worldPreparingTitle", world.displayName)
        }
    }

    private var message: String {
        switch availability {
        case .ready:
            L10n.string("downloadCardReadyMessage")
        case let .failed(message):
            message
        case .locked:
            L10n.string("worldSwitchLockedHint")
        case .needsDownload:
            L10n.string("downloadCardMissingMessage")
        case .downloading:
            L10n.string("downloadWorldDownloading")
        }
    }

    // MARK: - Progress

    private func progressBlock(_ progress: Double) -> some View {
        VStack(spacing: Theme.space2) {
            ProgressView(value: progress)
                .tint(Theme.ochre)
                .scaleEffect(x: 1, y: 1.6, anchor: .center)
                .accessibilityLabel(L10n.string("downloadProgress"))
                .accessibilityValue(L10n.format("percentSpoken", percent(progress)))

            Text(L10n.format("percent", percent(progress)))
                .font(.nunito(15, weight: .heavy))
                .foregroundStyle(Theme.inkSoft)
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private func percent(_ progress: Double) -> Int {
        Int((min(max(progress, 0), 1) * 100).rounded())
    }

    // MARK: - Actions

    private var actions: some View {
        VStack(spacing: Theme.space3) {
            switch availability {
            case .ready:
                primaryButton(
                    title: L10n.format("openWorld", world.displayName),
                    identifier: "home.download.open",
                    action: onOpen
                )
            case .downloading:
                Text(L10n.string("downloadingEllipsis"))
                    .font(.nunito(17, weight: .heavy))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Theme.paperDeep, in: Capsule())
                    .accessibilityIdentifier("home.download.status")
            case .failed, .needsDownload:
                primaryButton(
                    title: availability == .needsDownload
                        ? L10n.string("download")
                        : L10n.string("retry"),
                    identifier: "home.download.retry",
                    action: onPrimary
                )
            case .locked:
                EmptyView()
            }

            Button(action: onDownloadAll) {
                VStack(spacing: 1) {
                    Text(L10n.string("downloadAllWorlds"))
                        .font(.nunito(14, weight: .heavy))
                    Text(L10n.string("for_grownups"))
                        .font(.nunito(11, weight: .semibold))
                        .opacity(0.85)
                }
                .foregroundStyle(Theme.inkSoft)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Theme.paperDeep, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.download.all")
            .accessibilityLabel(L10n.string("downloadAllWorldsGrownups"))
        }
    }

    private func primaryButton(
        title: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.nunito(18, weight: .black))
                .foregroundStyle(Theme.cream)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Theme.ochre, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.15), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}
