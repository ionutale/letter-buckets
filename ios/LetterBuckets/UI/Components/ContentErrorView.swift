import SwiftUI

/// Shown at launch when the bundled content cannot be loaded. Never a crash and
/// never a blank board: the child sees a calm explanation, and the technical
/// detail stays in Debug builds.
struct ContentErrorView: View {
    let error: ContentError

    var body: some View {
        VStack(spacing: Theme.space5) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Theme.ochre)
                .accessibilityHidden(true)

            Text(L10n.string("contentUnavailable"))
                .font(.nunito(26, weight: .bold))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(error.message)
                .font(.nunito(17))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

#if DEBUG
            Text(error.detail)
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(Theme.space3)
                .background(Theme.paperDeep, in: RoundedRectangle(cornerRadius: Theme.radiusSmall))
                .textSelection(.enabled)
                .accessibilityIdentifier("content.error.detail")
#endif
        }
        .padding(Theme.space6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.paper)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("content.error")
    }
}
