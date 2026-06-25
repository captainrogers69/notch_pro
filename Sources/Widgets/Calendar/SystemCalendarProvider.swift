import EventKit

@MainActor
final class SystemCalendarProvider: CalendarProviding {
    private let store = EKEventStore()

    func requestAccess() async -> Bool {
        do {
            return try await store.requestFullAccessToEvents()
        } catch {
            return false
        }
    }

    func upcomingEvents(limit: Int) async -> [CalendarEvent] {
        let now = Date()
        let end = Calendar.current.date(byAdding: .day, value: 7, to: now) ?? now
        let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
        let ekEvents = store.events(matching: predicate)
            .sorted { $0.startDate < $1.startDate }
            .prefix(limit)
        return ekEvents.map { CalendarEvent(title: $0.title ?? "", startDate: $0.startDate) }
    }
}
