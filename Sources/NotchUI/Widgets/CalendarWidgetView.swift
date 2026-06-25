import SwiftUI

@MainActor
struct CalendarWidgetView: View {
    let widget: CalendarWidget

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().background(Color.white.opacity(0.1)).padding(.vertical, 6)
            content
            Spacer(minLength: 0)
            if let level = widget.batteryLevel {
                batteryRow(level: level)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        HStack {
            Text(Date(), format: .dateTime.weekday(.wide).month().day())
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
            Spacer()
        }
    }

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
                Text("No upcoming events")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.35))
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(widget.upcomingEvents, id: \.startDate) { event in
                        eventRow(event)
                    }
                }
            }
        }
    }

    private func eventRow(_ event: CalendarEvent) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color.blue)
                .frame(width: 6, height: 6)
            Text(event.title)
                .font(.system(size: 11))
                .foregroundColor(.white)
                .lineLimit(1)
            Spacer()
            Text(relativeTime(for: event.startDate))
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.45))
                .lineLimit(1)
        }
    }

    private func batteryRow(level: Int) -> some View {
        HStack(spacing: 6) {
            Image(systemName: batteryIcon(for: level))
                .font(.system(size: 10))
                .foregroundColor(level <= 20 ? .red : .white.opacity(0.4))
            Text("\(level)%")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.4))
            Spacer()
        }
        .padding(.top, 4)
    }

    private func relativeTime(for date: Date) -> String {
        let seconds = date.timeIntervalSinceNow
        guard seconds > 0 else {
            return date.formatted(.dateTime.hour().minute())
        }
        let minutes = Int(seconds / 60)
        if minutes < 60 {
            return "in \(minutes)m"
        } else {
            let hours = minutes / 60
            return "in \(hours)h"
        }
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
