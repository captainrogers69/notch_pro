enum WidgetID: String, Sendable, Equatable, Hashable, CaseIterable {
    case media
    case calendar
    case fileShelf
    case aiAction
    // v2 stubs — not registered in MVP, not implemented
    case notifications
    case liveActivity
}
