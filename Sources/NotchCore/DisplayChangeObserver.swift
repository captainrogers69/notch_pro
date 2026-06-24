import AppKit
import os

@MainActor
final class DisplayChangeObserver {
    private let bus: EventBus
    private let geometryProvider: NotchGeometryProvider
    private let appState: AppState
    private let logger = Logger(subsystem: "com.notchpro.app", category: "notchGeometry")
    private var observer: NSObjectProtocol?

    init(bus: EventBus, geometryProvider: NotchGeometryProvider, appState: AppState) {
        self.bus = bus
        self.geometryProvider = geometryProvider
        self.appState = appState
    }

    func start() {
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in
                self.handleDisplayChange()
            }
        }
        // Compute geometry immediately on start.
        handleDisplayChange()
    }

    func stop() {
        if let observer {
            NotificationCenter.default.removeObserver(observer)
        }
        observer = nil
    }

    private func handleDisplayChange() {
        let geometry = geometryProvider.currentGeometry()
        logger.info("Display config changed: hasPhysicalNotch=\(geometry.hasPhysicalNotch), frame=\(geometry.frame.debugDescription)")
        appState.update(geometry: geometry)
        bus.publish(.displayConfigChanged)
    }
}
