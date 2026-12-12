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
                            title: L10n.format("level_number", level),
                            message: L10n.string("levelNotReady"),
                            onBack: { model.goBack() }
                        )
                    }
                case .wordBook:
                    WordBookView(model: model)
                case .album:
                    AlbumView(model: model)
                case .progress:
                    ProgressScreenView(model: model)
                case .settings:
                    SettingsView(model: model)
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
        .statusBarHidden(model.hidesSystemUI)
        .persistentSystemOverlays(model.hidesSystemUI ? .hidden : .automatic)
        .onChange(of: scenePhase) { _, phase in
            model.audio.handleScenePhase(phase)
        }
        .fullScreenCover(item: $model.wordPanel) { state in
            Group {
                if let session = model.session {
                    WordPanelView(model: model, session: session, state: state)
                } else {
                    // A damaged route without a session must not leave a blank
                    // cover; close it immediately.
                    Color.clear.onAppear { model.wordPanel = nil }
                }
            }
            // The full-screen cover is its own presentation, so it needs the
            // capture-only system-UI hiding as well as the root route.
            .statusBarHidden(model.hidesSystemUI)
            .persistentSystemOverlays(model.hidesSystemUI ? .hidden : .automatic)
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
