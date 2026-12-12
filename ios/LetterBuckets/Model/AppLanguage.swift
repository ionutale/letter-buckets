import Foundation

/// One of the five shipped content languages.
///
/// `alphabet` mirrors the uppercase game alphabets validated by
/// `src/lib/content/rules.ts` and the content exporter: Italian is accent-free
/// and German deliberately omits `ß` because a single tile cannot become `SS`.
enum AppLanguage: String, CaseIterable, Codable, Identifiable {
    case en
    case it
    case ro
    case de
    case ru

    var id: String { rawValue }

    /// The language's own name, shown in Settings.
    var nativeName: String {
        switch self {
        case .en: "English"
        case .it: "Italiano"
        case .ro: "Română"
        case .de: "Deutsch"
        case .ru: "Русский"
        }
    }

    /// Every letter a word in this language may contain.
    var alphabet: String {
        switch self {
        case .en, .it:
            "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        case .de:
            "ABCDEFGHIJKLMNOPQRSTUVWXYZÄÖÜ"
        case .ro:
            "ABCDEFGHIJKLMNOPQRSTUVWXYZĂÂÎȘȚ"
        case .ru:
            "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"
        }
    }

    /// The first supported language in the system preference list, or English.
    static func systemDefault(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        for identifier in preferredLanguages {
            let code = identifier
                .split(whereSeparator: { $0 == "-" || $0 == "_" })
                .first
                .map(String.init)?
                .lowercased()

            if let code, let language = AppLanguage(rawValue: code) {
                return language
            }
        }
        return .en
    }
}
