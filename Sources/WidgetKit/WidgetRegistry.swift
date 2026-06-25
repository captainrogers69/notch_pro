import os

@MainActor
final class WidgetRegistry {
    static let shared = WidgetRegistry()
    private(set) var widgets: [any Widget] = []
    private let logger = Logger(subsystem: "com.notchpro.app", category: "widgetRegistry")

    func register(_ widget: any Widget) {
        widgets.append(widget)
        widget.activate()
        logger.info("Widget registered: \(widget.id.rawValue)")
    }

    func unregister(_ id: WidgetID) {
        guard let index = widgets.firstIndex(where: { $0.id == id }) else {
            logger.info("unregister called for unknown widget id: \(id.rawValue) — no-op")
            return
        }
        let widget = widgets[index]
        widgets.remove(at: index)
        widget.deactivate()  // deactivate AFTER removal so deactivate() can't re-register
        logger.info("Widget unregistered: \(id.rawValue)")
    }
}
