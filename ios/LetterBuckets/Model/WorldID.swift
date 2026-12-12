import Foundation

/// The three content worlds. World 1 ships in the app; worlds 2 and 3 ship as
/// downloadable packs whose asset paths are relative to the pack root.
enum WorldID: String, CaseIterable, Codable, Identifiable {
    case p1
    case p2
    case p3

    var id: String { rawValue }

    /// The player-facing world number, one-based.
    var number: Int {
        switch self {
        case .p1: 1
        case .p2: 2
        case .p3: 3
        }
    }

    /// The world that unlocks when this one is finished; `nil` after world 3.
    var next: WorldID? {
        switch self {
        case .p1: .p2
        case .p2: .p3
        case .p3: nil
        }
    }

    /// The folder name used by the generated assets and the pack layout.
    var assetFolder: String { rawValue }

    var displayName: String { L10n.string("world\(number)") }
}
