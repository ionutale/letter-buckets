import SwiftUI

/// The router. `AppModel` owns the route; this view only chooses the screen.
///
/// The download preparation card lives here, above the route switch, so it can
/// cover any screen. Task 13's level-50 “next world” action can therefore ask
/// for an unready world without the card appearing behind a level screen.
struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            Group {
                switch model.route {
                case .home:
                    HomeView(model: model)
                case .levelMap:
                    PlaceholderScreen(
                        title: "Level Map",
                        message: "The level map arrives with Task 11.",
                        onBack: { model.goBack() }
                    )
                case let .level(world, level):
                    PlaceholderScreen(
                        title: "Level \(level)",
                        message: "\(world.displayName) opens with the word panel in Task 12.",
                        onBack: { model.goBack() }
                    )
                case .wordBook:
                    PlaceholderScreen(
                        title: "Word Book",
                        message: "Every word you meet lands here.",
                        onBack: { model.goBack() }
                    )
                case .album:
                    PlaceholderScreen(
                        title: "Album",
                        message: "Stickers and badges fill the album.",
                        onBack: { model.goBack() }
                    )
                case .progress:
                    PlaceholderScreen(
                        title: "Progress",
                        message: "Your grown-ups see the numbers here.",
                        onBack: { model.goBack() }
                    )
                case .settings:
                    PlaceholderScreen(
                        title: "Settings",
                        message: "Language, narrator, sound and downloads arrive with Task 15.",
                        onBack: { model.goBack() }
                    )
                }
            }

            if let world = model.downloadCardWorld {
                downloadOverlay(for: world)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            model.audio.handleScenePhase(phase)
        }
    }

    private func downloadOverlay(for world: WorldID) -> some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .onTapGesture { model.closeDownloadCard() }
                .accessibilityHidden(true)

            DownloadCard(
                world: world,
                availability: model.availability(of: world),
                onPrimary: {
                    Task { await model.ensureWorldReady(world) }
                },
                onOpen: { model.openWorld(world) },
                onDownloadAll: { model.openSettings() },
                onClose: { model.closeDownloadCard() }
            )
            .padding(Theme.space5)
        }
        .transition(.opacity)
    }
}
