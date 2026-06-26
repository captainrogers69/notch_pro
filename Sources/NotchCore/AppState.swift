import Observation
import AppKit

enum HUDPresentation: Equatable, Sendable {
    case pill
    case expanded(WidgetID)
}

@Observable
@MainActor
final class AppState {
    private(set) var notchGeometry: NotchGeometry = .fallback
    var hudPresentation: HUDPresentation = .pill
    private(set) var licenseState: LicenseState = .unlicensed

    // Set by main.swift after widget creation; optional for testability
    var mediaWidget: MediaWidget?
    var calendarWidget: CalendarWidget?
    var fileShelfWidget: FileShelfWidget?
    var aiActionWidget: AIActionWidget?
    var timerWidget: TimerWidget?
    var cameraWidget: CameraWidget?

    var onSettings: (() -> Void)?

    func update(geometry: NotchGeometry) {
        notchGeometry = geometry
    }

    func update(licenseState: LicenseState) {
        self.licenseState = licenseState
    }
}
