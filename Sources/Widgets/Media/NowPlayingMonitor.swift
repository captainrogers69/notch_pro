import AppKit

@MainActor
final class NowPlayingMonitor {
    private let bus: EventBus
    private var observerMusic: NSObjectProtocol?
    private var observerSpotify: NSObjectProtocol?

    init(bus: EventBus) {
        self.bus = bus
    }

    func start() {
        guard observerMusic == nil else { return }
        let nc = DistributedNotificationCenter.default()

        observerMusic = nc.addObserver(
            forName: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                self?.handleAppleMusicNotification(notification)
            }
        }

        observerSpotify = nc.addObserver(
            forName: NSNotification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                self?.handleSpotifyNotification(notification)
            }
        }
    }

    func stop() {
        let nc = DistributedNotificationCenter.default()
        if let obs = observerMusic { nc.removeObserver(obs) }
        if let obs = observerSpotify { nc.removeObserver(obs) }
        observerMusic = nil
        observerSpotify = nil
    }

    private func handleAppleMusicNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let title = info["Name"] as? String ?? ""
        let artist = info["Artist"] as? String ?? ""
        let state = info["Player State"] as? String ?? ""
        let artworkData = info["artworkData"] as? Data
        bus.publish(.nowPlayingChanged(NowPlayingInfo(
            title: title,
            artist: artist,
            isPlaying: state == "Playing",
            artworkData: artworkData
        )))
    }

    private func handleSpotifyNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let title = info["Track Name"] as? String ?? ""
        let artist = info["Artist Name"] as? String ?? ""
        let state = info["Player State"] as? String ?? ""
        bus.publish(.nowPlayingChanged(NowPlayingInfo(
            title: title,
            artist: artist,
            isPlaying: state == "Playing",
            artworkData: nil
        )))
    }
}
