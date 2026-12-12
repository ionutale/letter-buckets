import Foundation

/// The single entry point for user-facing copy.
///
/// Keys are stable semantic identifiers (the web catalog's `snake_case` keys
/// plus the native additions), not English sentences. All values live in
/// `Resources/Localizable.xcstrings`, in all five shipped languages.
///
/// The selected language is the app's own language setting, not the process
/// locale. That is what makes the Settings language picker switch the whole
/// chrome at runtime. `L10n.setLanguage` is called by `AppModel` on load and on
/// every change; the per-language `.lproj` bundle is cached.
enum L10n {
    /// The localized value for `key` in the selected app language, or the key
    /// itself if the catalog is missing it. `ResourceTests` proves every shipped
    /// key exists in all five languages.
    static func string(_ key: String) -> String {
        let language = store.language
        if let bundle = store.bundle(for: language) {
            return bundle.localizedString(forKey: key, value: key, table: nil)
        }
        // The app bundle should always carry all five `.lproj` folders. This
        // fallback keeps a preview or a stripped build readable.
        return String(localized: String.LocalizationValue(key))
    }

    /// Formats a localized value with positional `%lld` / `%@` placeholders.
    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: string(key), arguments: arguments)
    }

    /// The language currently used by every `L10n` lookup.
    static var language: AppLanguage { store.language }

    /// Called by `AppModel` when the save loads and when Settings changes the
    /// language. Views re-render because the model forwards the progress
    /// publisher; the next lookup uses the new bundle.
    static func setLanguage(_ language: AppLanguage) {
        store.setLanguage(language)
    }

    /// R79 test isolation: return the process-global store to the source
    /// language. Unit tests that assert English copy call this in setUp and
    /// tearDown so another test's language switch cannot leak into them.
    static func reset() {
        store.setLanguage(.en)
    }

    private static let store = LanguageStore()
}

/// Thread-safe holder for the selected language and its cached bundle.
///
/// `L10n` is read from SwiftUI bodies and from `DownloadManager`'s main-actor
/// copy, so a small lock keeps the value deterministic without forcing every
/// call site onto an actor.
private final class LanguageStore: @unchecked Sendable {
    private let lock = NSLock()
    private var selected: AppLanguage = .systemDefault()
    private var bundles: [AppLanguage: Bundle] = [:]

    var language: AppLanguage {
        lock.lock()
        defer { lock.unlock() }
        return selected
    }

    func setLanguage(_ language: AppLanguage) {
        lock.lock()
        selected = language
        lock.unlock()
    }

    func bundle(for language: AppLanguage) -> Bundle? {
        lock.lock()
        if let cached = bundles[language] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard
            let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
            let bundle = Bundle(path: path)
        else { return nil }

        lock.lock()
        bundles[language] = bundle
        lock.unlock()
        return bundle
    }
}
