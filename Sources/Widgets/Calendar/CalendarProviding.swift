import Foundation

struct CalendarEvent: Sendable, Equatable {
    let title: String
    let startDate: Date
}

@MainActor
protocol CalendarProviding {
    func requestAccess() async -> Bool
    func upcomingEvents(limit: Int) async -> [CalendarEvent]
}
