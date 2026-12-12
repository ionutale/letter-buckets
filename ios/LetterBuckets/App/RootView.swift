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
                    LevelMapView(model: model)
                case let .level(_, level):
                    if model.session != nil {
                        LevelView(model: model, level: level)
                    } else {
                        // R32 keeps the session alive exactly while the level is
                        // active, so this is only a safety net for a damaged
                        // route; never an empty board.
                        PlaceholderScreen(
                            title: String(localized: "Level \(level)"),
                            message: String(localized: "This level is not ready."),
                            onBack: { model.goBack() }
                        )
                    }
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
            // The completion card is a modal surface: while it is up, the level
            // underneath must leave the accessibility tree so VoiceOver/Switch
            // Control cannot reach its back, Play again or buckets, and it must
            // not accept hit testing either.
            .accessibilityHidden(model.levelComplete != nil)
            .allowsHitTesting(model.levelComplete == nil)

            if let state = model.levelComplete {
                LevelCompleteView(model: model, state: state)
                    .transition(.opacity)
            }

            if let world = model.downloadCardWorld {
                downloadOverlay(for: world)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            model.audio.handleScenePhase(phase)
        }
        .fullScreenCover(item: $model.wordPanel) { state in
            if let session = model.session {
                WordPanelView(model: model, session: session, state: state)
            } else {
                // A damaged route without a session must not leave a blank
                // cover; close it immediately.
                Color.clear.onAppear { model.wordPanel = nil }
            }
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
