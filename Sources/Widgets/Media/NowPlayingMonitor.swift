import AppKit
import CoreFoundation

@MainActor
final class NowPlayingMonitor {
    private let bus: EventBus
    private var observerMusic: NSObjectProtocol?
    private var observerSpotify: NSObjectProtocol?

    // MediaRemote — loaded once, nil if framework unavailable
    private typealias MRGetNowPlayingInfoFn = @convention(c) (DispatchQueue, @escaping ([String: Any]?) -> Void) -> Void
    private var mrGetNowPlayingInfo: MRGetNowPlayingInfoFn?

    init(bus: EventBus) {
        self.bus = bus
        loadMediaRemote()
    }

    // MARK: - MediaRemote Dynamic Load

    private func loadMediaRemote() {
        guard let bundle = CFBundleCreate(
            kCFAllocatorDefault,
            URL(fileURLWithPath: "/System/Library/PrivateFrameworks/MediaRemote.framework") as CFURL
        ) else { return }
        guard let ptr = CFBundleGetFunctionPointerForName(bundle, "MRMediaRemoteGetNowPlayingInfo" as CFString) else { return }
        mrGetNowPlayingInfo = unsafeBitCast(ptr, to: MRGetNowPlayingInfoFn.self)
    }

    // MARK: - Start / Stop

    func start() {
        guard observerMusic == nil else { return }

        // Query current state immediately — fixes "Not Playing on launch"
        queryCurrentState()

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

    // MARK: - MediaRemote Initial Query

    private func queryCurrentState() {
        guard let getInfo = mrGetNowPlayingInfo else { return }
        getInfo(DispatchQueue.main) { [weak self] info in
            Task { @MainActor [weak self] in
                guard let self, let info else { return }
                let title = info["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? ""
                guard !title.isEmpty else { return }
                let artist = info["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? ""
                let rate = info["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double ?? 0
                let artworkData = info["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data
                self.bus.publish(.nowPlayingChanged(NowPlayingInfo(
                    title: title,
                    artist: artist,
                    isPlaying: rate > 0,
                    artworkData: artworkData
                )))
            }
        }
    }

    // MARK: - Notification Handlers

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
        let title = info["Name"] as? String ?? ""
        let artist = info["Artist"] as? String ?? ""
        let state = info["Player State"] as? String ?? ""
        bus.publish(.nowPlayingChanged(NowPlayingInfo(
            title: title,
            artist: artist,
            isPlaying: state == "Playing",
            artworkData: nil
        )))
    }
}
