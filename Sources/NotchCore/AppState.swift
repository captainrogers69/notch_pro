import Observation
import AppKit

// Placeholder — replaced by Sources/WidgetKit/WidgetID.swift in Task 7
enum WidgetID: String, Sendable, Equatable, Hashable, CaseIterable {
    case media
    case calendar
    case fileShelf
    case aiAction
    case notifications
    case liveActivity
}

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

    func update(geometry: NotchGeometry) {
        notchGeometry = geometry
    }

    func update(licenseState: LicenseState) {
        self.licenseState = licenseState
    }
}
