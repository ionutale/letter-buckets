import Foundation
import SwiftUI

@main
struct LetterBucketsApp: App {
    private enum Launch {
        case ready(ContentBundle)
        case failed(ContentError)
    }

    private let launch: Launch
    private let isUITest: Bool
    private let uiTestScenario: UITestScenario
    private let uiTestHintInterval: TimeInterval

    init() {
        let arguments = CommandLine.arguments
        isUITest = arguments.contains("--ui-test")
        if arguments.contains("--ui-test-unready-world") {
            uiTestScenario = .unreadyWorldOverLevelMap
        } else if arguments.contains("--ui-test-finished-level") {
            uiTestScenario = .finishedLevel
        } else if arguments.contains("--ui-test-later-chapter") {
            uiTestScenario = .laterChapter
        } else if arguments.contains("--ui-test-hard-hints") {
            uiTestScenario = .hardHints
        } else if arguments.contains("--ui-test-two-gaps") {
            uiTestScenario = .twoGapLevel
        } else if arguments.contains("--ui-test-chapter-ten") {
            uiTestScenario = .chapterTen
        } else if arguments.contains("--ui-test-collected") {
            uiTestScenario = .collected
        } else if arguments.contains("--ui-test-settings") {
            uiTestScenario = .settings
        } else if arguments.contains("--ui-test-long-word") {
            uiTestScenario = .longWord
        } else {
            uiTestScenario = .clean
        }
        uiTestHintInterval = arguments.contains("--ui-test-fast-hints") ? 0.25 : 8

        do {
            launch = .ready(try ContentLoader.load(bundle: .main))
        } catch let error as ContentError {
            launch = .failed(error)
        } catch {
            launch = .failed(.invalidContent(detail: error.localizedDescription))
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch launch {
                case let .ready(content):
                    AppRoot(
                        content: content,
                        isUITest: isUITest,
                        uiTestScenario: uiTestScenario,
                        uiTestHintInterval: uiTestHintInterval
                    )
                case let .failed(error):
                    ContentErrorView(error: error)
                }
            }
            .preferredColorScheme(.light)
        }
    }
}

/// Creates the observable app model once and keeps it alive for the window.
private struct AppRoot: View {
    @StateObject private var model: AppModel

    @MainActor
    init(
        content: ContentBundle,
        isUITest: Bool,
        uiTestScenario: UITestScenario,
        uiTestHintInterval: TimeInterval
    ) {
        _model = StateObject(
            wrappedValue: isUITest
                ? AppModel.uiTest(
                    content: content,
                    scenario: uiTestScenario,
                    hintInterval: uiTestHintInterval
                )
                : AppModel.live(content: content)
        )
    }

    var body: some View {
        RootView()
            .environmentObject(model)
            .environment(\.locale, Locale(identifier: model.language.rawValue))
            .task {
                await model.startGameCenter()
            }
    }
}
