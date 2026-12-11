import SwiftUI

/// Placeholder router for the Task 4 scaffold. Task 10 moves route ownership
/// into `AppModel`; until then local `@State` is enough to prove the shell.
struct RootView: View {
    @State private var route: AppRoute = .home

    var body: some View {
        Group {
            switch route {
            case .home:
                HomeView(
                    onPlay: { route = .levelMap },
                    onSettings: { route = .settings }
                )
            case .levelMap:
                PlaceholderScreen(
                    title: "Level Map",
                    message: "The level map arrives with Task 11.",
                    onBack: { route = .home }
                )
            case .level(let world, let level):
                PlaceholderScreen(
                    title: "Level \(level)",
                    message: "\(world.displayName) opens with the word panel in Task 12.",
                    onBack: { route = .levelMap }
                )
            case .wordBook:
                PlaceholderScreen(
                    title: "Word Book",
                    message: "Every word you meet lands here.",
                    onBack: { route = .home }
                )
            case .album:
                PlaceholderScreen(
                    title: "Album",
                    message: "Stickers and badges fill the album.",
                    onBack: { route = .home }
                )
            case .progress:
                PlaceholderScreen(
                    title: "Progress",
                    message: "Your grown-ups see the numbers here.",
                    onBack: { route = .home }
                )
            case .settings:
                PlaceholderScreen(
                    title: "Settings",
                    message: "Language, narrator, sound and downloads arrive with Task 15.",
                    onBack: { route = .home }
                )
            }
        }
    }
}
