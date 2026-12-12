import SwiftUI

/// The grown-ups download screen. It lists worlds 2 and 3 for the active
/// language and narrator, starts `DownloadManager.downloadAllWorlds`, and shows
/// live progress, a readable failure and a per-world retry.
///
/// It deliberately never prints a manifest version. A stale but complete pack
/// reports `.missing` (R29), so the row says “needs preparing” and a new
/// download replaces it with visible progress.
struct DownloadWorldsView: View {
    @ObservedObject var model: AppModel

    @Environment(\.dismiss) private var dismiss

    private let worlds: [WorldID] = [.p2, .p3]

    private var isDownloading: Bool {
        worlds.contains {
            if case .downloading = model.packStatus(for: $0) { return true }
            return false
        }
    }

    private var hasFailure: Bool {
        worlds.contains {
            if case .failed = model.packStatus(for: $0) { return true }
            return false
        }
    }

    private var allReady: Bool {
        worlds.allSatisfy { model.packStatus(for: $0) == .ready }
    }

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()

            VStack(spacing: Theme.space2) {
                header
                    .padding(.top, Theme.space2)

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: Theme.space3) {
                        Text(L10n.string("downloadIntro"))
                        .font(.nunito(14, weight: .semibold))
                        .foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)

                        ForEach(worlds) { world in
                            worldCard(world)
                        }

                        Text(overallStatus)
                            .font(.nunito(13, weight: .bold))
                            .foregroundStyle(hasFailure ? Theme.berry : Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("downloadWorlds.status")

                        startButton
                    }
                    .padding(.vertical, Theme.space2)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, Theme.space4)
            .padding(.bottom, Theme.space2)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.space3) {
            BackButton(identifier: "downloadWorlds.back") { dismiss() }

            VStack(alignment: .leading, spacing: 0) {
                Text(L10n.string("downloadAllWorlds"))
                    .font(.nunito(22, weight: .black))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("downloadWorlds.title")

                Text(L10n.string("for_grownups"))
                    .font(.nunito(12, weight: .bold))
                    .foregroundStyle(Theme.inkSoft)
            }

            Spacer(minLength: Theme.space2)
        }
    }

    // MARK: - World cards

    private func worldCard(_ world: WorldID) -> some View {
        let status = model.packStatus(for: world)

        return VStack(alignment: .leading, spacing: Theme.space2) {
            HStack(spacing: Theme.space2) {
                Image(systemName: symbol(for: status))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(color(for: status))
                    .frame(width: 40, height: 40)
                    .background(Theme.paper, in: Circle())

                VStack(alignment: .leading, spacing: 1) {
                    Text(world.displayName)
                        .font(.nunito(17, weight: .black))
                        .foregroundStyle(Theme.ink)
                        .accessibilityIdentifier("downloadWorlds.world.\(world.rawValue).name")

                    Text(title(for: status))
                        .font(.nunito(12, weight: .heavy))
                        .foregroundStyle(Theme.inkSoft)
                }

                Spacer(minLength: Theme.space2)
            }

            Text(message(for: status))
                .font(.nunito(13, weight: .semibold))
                .foregroundStyle(color(for: status))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("downloadWorlds.world.\(world.rawValue).status")

            if case let .downloading(progress) = status {
                ProgressView(value: progress)
                    .tint(Theme.ochre)
                    .scaleEffect(x: 1, y: 1.5, anchor: .center)
                    .accessibilityIdentifier("downloadWorlds.world.\(world.rawValue).progress")
                    .accessibilityLabel(L10n.string("downloadProgress"))
                    .accessibilityValue(L10n.format("percentSpoken", percent(progress)))
            }

            switch status {
            case .failed:
                retryButton(world, title: L10n.string("retry"))
            case .missing:
                retryButton(world, title: L10n.string("download"))
            case .ready:
                previewButton(world)
            case .downloading:
                EmptyView()
            }
        }
        .padding(Theme.space4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paperDeep, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.border, lineWidth: 2)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("downloadWorlds.world.\(world.rawValue)")
    }

    private func retryButton(_ world: WorldID, title: String) -> some View {
        Button {
            Task { await model.downloadWorld(world) }
        } label: {
            Text(title)
                .font(.nunito(15, weight: .heavy))
                .foregroundStyle(Theme.cream)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Theme.ochre, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("downloadWorlds.world.\(world.rawValue).retry")
    }

    /// App Review and grown-ups: open a ready world without writing progress.
    /// The sheet dismisses first so the route change lands on the map, not
    /// behind the remaining cover.
    private func previewButton(_ world: WorldID) -> some View {
        Button {
            dismiss()
            model.previewWorld(world)
        } label: {
            Text(L10n.format("previewWorld", world.displayName))
                .font(.nunito(15, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Theme.paper, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.ochre, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("downloadWorlds.world.\(world.rawValue).preview")
    }

    // MARK: - Start

    private var startButton: some View {
        Button {
            Task { await model.downloadAllWorlds() }
        } label: {
            Text(startTitle)
                .font(.nunito(18, weight: .black))
                .foregroundStyle(Theme.cream)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(isDownloading ? Theme.border : Theme.ochre, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.15), lineWidth: 2))
        }
        .buttonStyle(.plain)
        .disabled(isDownloading || allReady)
        .accessibilityIdentifier("downloadWorlds.start")
        .accessibilityHint(
            allReady ? L10n.string("downloadAllReady") : L10n.string("downloadIntro")
        )
    }

    private var startTitle: String {
        if isDownloading { return L10n.string("downloadingEllipsis") }
        if allReady { return L10n.string("allWorldsReady") }
        if hasFailure { return L10n.string("retry") }
        return L10n.string("downloadAllWorlds")
    }

    // MARK: - Copy

    private var overallStatus: String {
        if isDownloading {
            return L10n.string("downloadPreparingWorlds")
        }
        if hasFailure {
            return L10n.string("downloadSomeFailed")
        }
        if allReady {
            return L10n.string("downloadAllReady")
        }
        return L10n.string("downloadNoneYet")
    }

    private func title(for status: PackStatus) -> String {
        switch status {
        case .missing: L10n.string("downloadNeedsPreparing")
        case .downloading: L10n.string("downloadDownloading")
        case .ready: L10n.string("downloadReady")
        case .failed: L10n.string("downloadStopped")
        }
    }

    private func message(for status: PackStatus) -> String {
        switch status {
        case .missing:
            L10n.string("downloadWorldMissing")
        case .downloading:
            L10n.string("downloadWorldDownloading")
        case .ready:
            L10n.string("downloadWorldReady")
        case let .failed(message):
            message
        }
    }

    private func symbol(for status: PackStatus) -> String {
        switch status {
        case .missing: "arrow.down.circle"
        case .downloading: "arrow.down.circle.fill"
        case .ready: "checkmark.circle.fill"
        case .failed: "exclamationmark.triangle.fill"
        }
    }

    private func color(for status: PackStatus) -> Color {
        switch status {
        case .ready: Theme.sage
        case .failed: Theme.berry
        case .missing, .downloading: Theme.ochre
        }
    }

    private func percent(_ progress: Double) -> Int {
        Int((min(max(progress, 0), 1) * 100).rounded())
    }
}
