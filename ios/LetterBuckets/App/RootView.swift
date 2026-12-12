import SwiftUI

/// The router. `AppModel` owns the route; this view only chooses the screen.
struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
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
        .onChange(of: scenePhase) { _, phase in
            model.audio.handleScenePhase(phase)
        }
    }
}
