import Observation
import AppKit

// Placeholder — replaced by Sources/WidgetKit/WidgetID.swift in Task 7.
enum WidgetID: String, Sendable, Equatable, CaseIterable {
    case nowPlaying
    case fileShelf
    case aiActions
    case clipboard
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
