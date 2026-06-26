import AppKit
import AVFoundation
import Observation

enum CameraAccessStatus: Equatable, Sendable {
    case unknown
    case authorized
    case denied
}

@Observable
@MainActor
final class CameraWidget: Widget {
    let id: WidgetID = .camera
    let preferredOrder: Int = 5
    let supportsExpandedPresentation: Bool = true

    private(set) var accessStatus: CameraAccessStatus = .unknown

    func activate() {
        let current = AVCaptureDevice.authorizationStatus(for: .video)
        if current == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { _ in
                Task { @MainActor [weak self] in self?.refreshStatus() }
            }
        } else {
            refreshStatus()
        }
    }

    func deactivate() {}

    func refreshStatus() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:             accessStatus = .authorized
        case .denied, .restricted:   accessStatus = .denied
        case .notDetermined:          accessStatus = .unknown
        @unknown default:             accessStatus = .unknown
        }
    }

    func openCameraSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") else { return }
        NSWorkspace.shared.open(url)
    }
}
