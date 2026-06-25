import Observation
import IOKit.ps

enum CalendarAccessState: Equatable, Sendable {
    case notDetermined
    case granted
    case denied
}

@Observable
@MainActor
final class CalendarWidget: Widget {
    let id: WidgetID = .calendar
    let preferredOrder: Int = 1
    let supportsExpandedPresentation: Bool = true

    private(set) var upcomingEvents: [CalendarEvent] = []
    private(set) var accessState: CalendarAccessState = .notDetermined

    private let provider: any CalendarProviding
    private var loadTask: Task<Void, Never>?

    init(provider: any CalendarProviding = SystemCalendarProvider()) {
        self.provider = provider
    }

    private(set) var batteryLevel: Int? = nil

    func activate() {
        guard loadTask == nil else { return }
        loadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            // Read battery off main thread, update on main
            let level = await Task.detached { CalendarWidget.readBatteryLevel() }.value
            self.batteryLevel = level
            let granted = await self.provider.requestAccess()
            guard !Task.isCancelled else { return }
            if granted {
                self.accessState = .granted
                self.upcomingEvents = await self.provider.upcomingEvents(limit: 5)
            } else {
                self.accessState = .denied
            }
        }
    }

    func deactivate() {
        loadTask?.cancel()
        loadTask = nil
        upcomingEvents = []
        accessState = .notDetermined
        batteryLevel = nil
    }

    private nonisolated static func readBatteryLevel() -> Int? {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let list = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [AnyObject]
        guard let source = list.first else { return nil }
        guard let desc = IOPSGetPowerSourceDescription(info, source as CFTypeRef).takeUnretainedValue() as? [String: Any] else { return nil }
        return desc[kIOPSCurrentCapacityKey as String] as? Int
    }
}
