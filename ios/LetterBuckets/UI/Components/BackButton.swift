import SwiftUI

/// The round paper back button the collection screens share.
struct BackButton: View {
    let identifier: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .background(Theme.paperDeep, in: Circle())
                .overlay(Circle().strokeBorder(Theme.border, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(String(localized: "Back"))
    }
}
