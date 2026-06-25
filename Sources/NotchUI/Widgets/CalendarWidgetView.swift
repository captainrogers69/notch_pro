import SwiftUI

@MainActor
struct CalendarWidgetView: View {
    let widget: CalendarWidget
    private let cal = Calendar.current

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            monthHeader
            weekStrip
                .padding(.vertical, 6)
            Divider().background(Color.white.opacity(0.08))
            content
                .padding(.top, 6)
            Spacer(minLength: 0)
            if let level = widget.batteryLevel {
                batteryRow(level: level)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Month Header

    private var monthHeader: some View {
        Text(Date(), format: .dateTime.month(.abbreviated))
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.white)
    }

    // MARK: - Week Strip

    private var weekStrip: some View {
        let today = Date()
        let days: [Date] = (-2...2).compactMap { cal.date(byAdding: .day, value: $0, to: today) }

        return HStack(spacing: 4) {
            ForEach(days, id: \.self) { date in
                dayCell(date: date, isToday: cal.isDateInToday(date))
            }
        }
    }

    private func dayCell(date: Date, isToday: Bool) -> some View {
        VStack(spacing: 2) {
            Text(date, format: .dateTime.weekday(.abbreviated))
                .font(.system(size: 8))
                .foregroundColor(isToday ? .white : .white.opacity(0.35))
            ZStack {
                if isToday {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 20, height: 20)
                }
                Text(date, format: .dateTime.day())
                    .font(.system(size: 10, weight: isToday ? .bold : .regular))
                    .foregroundColor(isToday ? .black : .white.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Events Content

    @ViewBuilder
    private var content: some View {
        switch widget.accessState {
        case .denied:
            Text("Calendar access denied")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.35))
        case .notDetermined:
            Text("Loading…")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.35))
        case .granted:
            if widget.upcomingEvents.isEmpty {
                Text("No Events")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.35))
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(widget.upcomingEvents, id: \.startDate) { event in
                        eventRow(event)
                    }
                }
            }
        }
    }

    private func eventRow(_ event: CalendarEvent) -> some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Color.blue)
                .frame(width: 5, height: 5)
            Text(event.title)
                .font(.system(size: 10))
                .foregroundColor(.white)
                .lineLimit(1)
            Spacer()
            Text(relativeTime(for: event.startDate))
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.4))
        }
    }

    // MARK: - Battery

    private func batteryRow(level: Int) -> some View {
        HStack(spacing: 5) {
            Image(systemName: batteryIcon(for: level))
                .font(.system(size: 10))
                .foregroundColor(level <= 20 ? .red : .white.opacity(0.35))
            Text("\(level)%")
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.35))
            Spacer()
        }
        .padding(.top, 4)
    }

    // MARK: - Helpers

    private func relativeTime(for date: Date) -> String {
        let s = date.timeIntervalSinceNow
        guard s > 0 else { return date.formatted(.dateTime.hour().minute()) }
        let m = Int(s / 60)
        return m < 60 ? "in \(m)m" : "in \(m / 60)h"
    }

    private func batteryIcon(for level: Int) -> String {
        switch level {
        case 76...: return "battery.100"
        case 51...: return "battery.75"
        case 26...: return "battery.50"
        case 11...: return "battery.25"
        default:    return "battery.0"
        }
    }
}
