import SwiftUI

@main
struct LetterBucketsApp: App {
    private enum Launch {
        case ready(ContentBundle)
        case failed(ContentError)
    }

    private let launch: Launch
    private let isUITest: Bool

    init() {
        isUITest = CommandLine.arguments.contains("--ui-test")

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
                    AppRoot(content: content, isUITest: isUITest)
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
    init(content: ContentBundle, isUITest: Bool) {
        _model = StateObject(
            wrappedValue: isUITest
                ? AppModel.uiTest(content: content)
                : AppModel.live(content: content)
        )
    }

    var body: some View {
        RootView()
            .environmentObject(model)
    }
}
