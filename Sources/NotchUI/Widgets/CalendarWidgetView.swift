import SwiftUI

@MainActor
struct CalendarWidgetView: View {
    let widget: CalendarWidget

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date(), style: .date)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white.opacity(0.7))

            Group {
                switch widget.accessState {
                case .denied:
                    Text("Calendar access denied")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.4))
                case .notDetermined:
                    Text("Loading\u{2026}")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.4))
                case .granted:
                    if widget.upcomingEvents.isEmpty {
                        Text("No upcoming events")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.4))
                    } else {
                        ForEach(widget.upcomingEvents, id: \.startDate) { event in
                            HStack {
                                Text(event.title)
                                    .font(.system(size: 10))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Spacer()
                                Text(event.startDate, style: .time)
                                    .font(.system(size: 9))
                                    .foregroundColor(.white.opacity(0.5))
                            }
                        }
                    }
                }
            }

            if let level = widget.batteryLevel {
                Divider().background(Color.white.opacity(0.15))
                HStack {
                    Image(systemName: batteryIcon(for: level))
                        .font(.system(size: 10))
                        .foregroundColor(level <= 20 ? .red : .white.opacity(0.6))
                    Text("\(level)%")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.6))
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func batteryIcon(for level: Int) -> String {
        switch level {
        case 76...: return "battery.100"
        case 51...: return "battery.75"
        case 26...: return "battery.50"
        case 11...: return "battery.25"
        default: return "battery.0"
        }
    }
}
