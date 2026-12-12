import Foundation
import SwiftUI

/// Parsed launch arguments. Capture-only flags stay inert unless the launch is
/// already a `--ui-test` run, so a normal launch can never lose the system
/// chrome.
struct LaunchArguments {
    let isUITest: Bool
    let hidesSystemUI: Bool

    init(_ arguments: [String]) {
        isUITest = arguments.contains("--ui-test")
        hidesSystemUI = isUITest && arguments.contains("--ui-test-hide-system-ui")
    }
}

@main
struct LetterBucketsApp: App {
    private enum Launch {
        case ready(ContentBundle)
        case failed(ContentError)
    }

    private let launch: Launch
    private let isUITest: Bool
    private let uiTestScenario: UITestScenario
    private let uiTestLanguage: AppLanguage
    private let uiTestHintInterval: TimeInterval
    /// Capture-only: hide the status bar and home indicator so store PNGs
    /// contain only the app UI. Normal launches and every other UI test keep
    /// the system chrome.
    private let hidesSystemUI: Bool

    init() {
        let arguments = CommandLine.arguments
        let launchArguments = LaunchArguments(arguments)
        isUITest = launchArguments.isUITest
        hidesSystemUI = launchArguments.hidesSystemUI
        // `--ui-test-language=it` seeds the deterministic save in that language
        // and makes L10n render the whole chrome in it. Used by the store
        // screenshot set (and any future localized fixture).
        uiTestLanguage = arguments
            .first { $0.hasPrefix("--ui-test-language=") }
            .map { String($0.dropFirst("--ui-test-language=".count)) }
            .flatMap(AppLanguage.init(rawValue:))
            ?? .en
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
        } else if arguments.contains("--ui-test-ready-world-two") {
            uiTestScenario = .readyWorldTwo
        } else if arguments.contains("--ui-test-ready-worlds") {
            uiTestScenario = .readyWorlds
        } else if arguments.contains("--ui-test-screenshot-complete") {
            uiTestScenario = .screenshotComplete
        } else if arguments.contains("--ui-test-screenshot-album") {
            uiTestScenario = .screenshotAlbum
        } else if arguments.contains("--ui-test-screenshot") {
            uiTestScenario = .screenshot
        } else {
            uiTestScenario = .clean
        }
        if arguments.contains("--ui-test-fast-hints") {
            uiTestHintInterval = 0.25
        } else if arguments.contains("--ui-test-no-hints") {
            // Screenshot and layout tests must not have an idle chain rewrite
            // the board between a tap and a measurement.
            uiTestHintInterval = 86_400
        } else {
            uiTestHintInterval = 8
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
                        uiTestScenario: uiTestScenario,
                        uiTestLanguage: uiTestLanguage,
                        uiTestHintInterval: uiTestHintInterval,
                        hidesSystemUI: hidesSystemUI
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
        uiTestLanguage: AppLanguage,
        uiTestHintInterval: TimeInterval,
        hidesSystemUI: Bool
    ) {
        _model = StateObject(
            wrappedValue: isUITest
                ? AppModel.uiTest(
                    content: content,
                    scenario: uiTestScenario,
                    language: uiTestLanguage,
                    hintInterval: uiTestHintInterval,
                    hidesSystemUI: hidesSystemUI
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
