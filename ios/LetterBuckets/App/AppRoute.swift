enum AppRoute: Equatable {
    case home
    case levelMap
    case level(world: WorldID, level: Int)
    case wordBook
    case album
    case progress
    case settings
}
