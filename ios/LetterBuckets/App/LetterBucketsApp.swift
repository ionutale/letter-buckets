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

    init() {
        let arguments = CommandLine.arguments
        isUITest = arguments.contains("--ui-test")
        if arguments.contains("--ui-test-unready-world") {
            uiTestScenario = .unreadyWorldOverLevelMap
        } else if arguments.contains("--ui-test-finished-level") {
            uiTestScenario = .finishedLevel
        } else if arguments.contains("--ui-test-later-chapter") {
            uiTestScenario = .laterChapter
        } else {
            uiTestScenario = .clean
        }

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
                        uiTestScenario: uiTestScenario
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
    init(content: ContentBundle, isUITest: Bool, uiTestScenario: UITestScenario) {
        _model = StateObject(
            wrappedValue: isUITest
                ? AppModel.uiTest(content: content, scenario: uiTestScenario)
                : AppModel.live(content: content)
        )
    }

    var body: some View {
        RootView()
            .environmentObject(model)
    }
}
