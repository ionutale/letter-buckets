enum AppRoute: Equatable {
    case home
    case levelMap
    case level(world: WorldID, level: Int)
    case wordBook
    case album
    case progress
    case settings
}

// MARK: - Task 5 handoff

/// Temporary stand-in for the content model's `WorldID`.
///
/// Task 5 owns `Model/WorldID.swift` and will add `Codable`, `assetFolder` and
/// the pack-facing surface. Delete this local copy when that file lands so the
/// app keeps exactly one `WorldID` definition.
enum WorldID: String, CaseIterable, Identifiable {
    case p1
    case p2
    case p3

    var id: String { rawValue }

    var number: Int {
        switch self {
        case .p1: 1
        case .p2: 2
        case .p3: 3
        }
    }

    var displayName: String { "World \(number)" }
}
