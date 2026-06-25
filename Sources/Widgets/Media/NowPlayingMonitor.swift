import Foundation

@MainActor
final class NowPlayingMonitor {
    private let bus: EventBus
    private var observer: NSObjectProtocol?

    init(bus: EventBus) {
        self.bus = bus
    }

    func start() {
        guard observer == nil else { return }
        let nc = DistributedNotificationCenter.default()
        observer = nc.addObserver(
            forName: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                self?.handleNotification(notification)
            }
        }
    }

    func stop() {
        if let obs = observer {
            DistributedNotificationCenter.default().removeObserver(obs)
            observer = nil
        }
    }

    private func handleNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let title = info["Name"] as? String ?? ""
        let artist = info["Artist"] as? String ?? ""
        let state = info["Player State"] as? String ?? ""
        let isPlaying = state == "Playing"
        bus.publish(.nowPlayingChanged(NowPlayingInfo(title: title, artist: artist, isPlaying: isPlaying)))
    }
}
