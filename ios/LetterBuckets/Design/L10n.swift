import Foundation

/// The single entry point for user-facing copy.
///
/// Keys are stable semantic identifiers (the web catalog's `snake_case` keys
/// plus the native additions), not English sentences. That keeps the source
/// copy out of the SwiftUI view tree and makes a missing translation a visible
/// key instead of silent English. All values live in
/// `Resources/Localizable.xcstrings`, in all five shipped languages.
enum L10n {
    /// The localized value for `key`, or the key itself if the catalog is
    /// missing it. `ResourceTests` proves every shipped key exists in all five
    /// languages, so a key reaching the UI is a build error, not a fallback.
    static func string(_ key: String) -> String {
        String(localized: String.LocalizationValue(key))
    }

    /// Formats a localized value with positional `%lld` / `%@` placeholders.
    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), arguments: arguments)
    }
}
