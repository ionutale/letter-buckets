import SwiftUI

@main
struct LetterBucketsApp: App {
    private let content: Result<ContentBundle, ContentError>

    init() {
        do {
            content = .success(try ContentLoader.load(bundle: .main))
        } catch let error as ContentError {
            content = .failure(error)
        } catch {
            content = .failure(.invalidContent(detail: error.localizedDescription))
        }
    }

    var body: some Scene {
        WindowGroup {
            contentView
                .preferredColorScheme(.light)
        }
    }

    @ViewBuilder
    private var contentView: some View {
        switch content {
        case .success:
            // Home owns the loaded bundle from Task 10 onwards.
            RootView()
        case let .failure(error):
            ContentErrorView(error: error)
        }
    }
}
