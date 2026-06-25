enum WidgetID: String, Sendable, Equatable, Hashable, CaseIterable {
    case media
    case calendar
    case fileShelf
    case aiAction
    case timer
    case camera
    // v2 stubs — not registered in MVP
    case notifications
    case liveActivity
}
