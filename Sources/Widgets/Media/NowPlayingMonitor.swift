import AppKit
import CoreFoundation

@MainActor
final class NowPlayingMonitor {
    private let bus: EventBus
    private var observerMusic: NSObjectProtocol?
    private var observerSpotify: NSObjectProtocol?

    private typealias MRGetNowPlayingInfoFn = @convention(c) (DispatchQueue, @escaping ([String: Any]?) -> Void) -> Void
    private var mrGetNowPlayingInfo: MRGetNowPlayingInfoFn?

    init(bus: EventBus) {
        self.bus = bus
        loadMediaRemote()
    }

    private func loadMediaRemote() {
        guard let bundle = CFBundleCreate(
            kCFAllocatorDefault,
            URL(fileURLWithPath: "/System/Library/PrivateFrameworks/MediaRemote.framework") as CFURL
        ) else { return }
        guard let ptr = CFBundleGetFunctionPointerForName(bundle, "MRMediaRemoteGetNowPlayingInfo" as CFString) else { return }
        mrGetNowPlayingInfo = unsafeBitCast(ptr, to: MRGetNowPlayingInfoFn.self)
    }

    func start() {
        guard observerMusic == nil else { return }
        queryCurrentState()
        let nc = DistributedNotificationCenter.default()

        observerMusic = nc.addObserver(
            forName: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in self?.handleAppleMusicNotification(notification) }
        }

        observerSpotify = nc.addObserver(
            forName: NSNotification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in self?.handleSpotifyNotification(notification) }
        }
    }

    func stop() {
        let nc = DistributedNotificationCenter.default()
        if let obs = observerMusic { nc.removeObserver(obs) }
        if let obs = observerSpotify { nc.removeObserver(obs) }
        observerMusic = nil
        observerSpotify = nil
    }

    private func queryCurrentState() {
        guard let getInfo = mrGetNowPlayingInfo else { return }
        getInfo(DispatchQueue.main) { [weak self] info in
            Task { @MainActor [weak self] in
                guard let self, let info else { return }
                let title = info["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? ""
                guard !title.isEmpty else { return }
                let artist   = info["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? ""
                let rate     = info["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double ?? 0
                let artwork  = info["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data
                let position = info["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? TimeInterval ?? 0
                let duration = info["kMRMediaRemoteNowPlayingInfoDuration"] as? TimeInterval ?? 0
                self.bus.publish(.nowPlayingChanged(NowPlayingInfo(
                    title: title, artist: artist, isPlaying: rate > 0,
                    artworkData: artwork, playbackPosition: position, duration: duration
                )))
            }
        }
    }

    private func handleAppleMusicNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let title    = info["Name"] as? String ?? ""
        let artist   = info["Artist"] as? String ?? ""
        let state    = info["Player State"] as? String ?? ""
        let artwork  = info["artworkData"] as? Data
        let position = info["Elapsed Time"] as? TimeInterval ?? 0
        let duration = info["Total Time"] as? TimeInterval ?? 0
        bus.publish(.nowPlayingChanged(NowPlayingInfo(
            title: title, artist: artist, isPlaying: state == "Playing",
            artworkData: artwork, playbackPosition: position, duration: duration,
            sourceApp: "com.apple.Music"
        )))
    }

    private func handleSpotifyNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let title    = info["Name"] as? String ?? ""
        let artist   = info["Artist"] as? String ?? ""
        let state    = info["Player State"] as? String ?? ""
        // Spotify sends duration in ms, position in seconds
        let durationMs = info["Duration"] as? Double ?? 0
        let position   = info["Playback Position"] as? TimeInterval ?? 0
        bus.publish(.nowPlayingChanged(NowPlayingInfo(
            title: title, artist: artist, isPlaying: state == "Playing",
            artworkData: nil, playbackPosition: position, duration: durationMs / 1000,
            sourceApp: "com.spotify.client"
        )))
    }
}
