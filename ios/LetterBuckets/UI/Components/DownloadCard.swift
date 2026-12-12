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
            .accessibilityLabel("Close")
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
            "\(world.displayName) is ready"
        case .failed:
            "The download stopped"
        case .locked:
            "\(world.displayName) is locked"
        case .needsDownload, .downloading:
            "Getting \(world.displayName) ready"
        }
    }

    private var message: String {
        switch availability {
        case .ready:
            "The pictures and voices are on this device. You can play offline."
        case let .failed(message):
            message
        case .locked:
            "Finish the previous world first."
        case .needsDownload:
            "Download the pictures and voices to play this world. Stay connected until it finishes."
        case .downloading:
            "Keep Letter Buckets open. You can start as soon as it is ready."
        }
    }

    // MARK: - Progress

    private func progressBlock(_ progress: Double) -> some View {
        VStack(spacing: Theme.space2) {
            ProgressView(value: progress)
                .tint(Theme.ochre)
                .scaleEffect(x: 1, y: 1.6, anchor: .center)
                .accessibilityLabel("Download progress")
                .accessibilityValue("\(percent(progress)) percent")

            Text("\(percent(progress))%")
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
                    title: "Open \(world.displayName)",
                    identifier: "home.download.open",
                    action: onOpen
                )
            case .downloading:
                Text("Downloading…")
                    .font(.nunito(17, weight: .heavy))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Theme.paperDeep, in: Capsule())
                    .accessibilityIdentifier("home.download.status")
            case .failed, .needsDownload:
                primaryButton(
                    title: availability == .needsDownload ? "Download" : "Try again",
                    identifier: "home.download.retry",
                    action: onPrimary
                )
            case .locked:
                EmptyView()
            }

            Button(action: onDownloadAll) {
                VStack(spacing: 1) {
                    Text("Download all worlds")
                        .font(.nunito(14, weight: .heavy))
                    Text("For grown-ups")
                        .font(.nunito(11, weight: .semibold))
                        .opacity(0.85)
                }
                .foregroundStyle(Theme.inkSoft)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Theme.paperDeep, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home.download.all")
            .accessibilityLabel("Download all worlds, for grown-ups")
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
