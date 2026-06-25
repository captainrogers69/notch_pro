import Foundation

enum AppEvent: Sendable, Equatable {
    case displayConfigChanged
    case hotkeyPressed(HotkeyID)
    case nowPlayingChanged(NowPlayingInfo)
    case aiActionRequested(actionID: AIActionID, clipboardSnapshot: String) // must never be logged at any level — see production-readiness.md §4.1
    case aiResultReady(actionID: AIActionID, result: AIActionResult)
    case fileDropped(FileShelfItem)
    case licenseStateChanged(LicenseState)
}

// Placeholder value types — implemented in their respective modules later.
// Defined here so AppEvent compiles as a closed enum from day one.

enum HotkeyID: String, Sendable, Equatable, CaseIterable {
    case aiSummarize
    case aiExplain
    case aiFixGrammar
    case aiTranslate
    case aiExplainError
}

struct NowPlayingInfo: Sendable, Equatable {
    let title: String
    let artist: String
    let isPlaying: Bool
    let artworkData: Data?
    let playbackPosition: TimeInterval
    let duration: TimeInterval
    let sourceApp: String?

    init(
        title: String,
        artist: String,
        isPlaying: Bool,
        artworkData: Data? = nil,
        playbackPosition: TimeInterval = 0,
        duration: TimeInterval = 0,
        sourceApp: String? = nil
    ) {
        self.title = title
        self.artist = artist
        self.isPlaying = isPlaying
        self.artworkData = artworkData
        self.playbackPosition = playbackPosition
        self.duration = duration
        self.sourceApp = sourceApp
    }

    static let empty = NowPlayingInfo(title: "", artist: "", isPlaying: false)
}

enum AIActionID: String, Sendable, Equatable, CaseIterable {
    case summarize
    case explain
    case fixGrammar
    case translate
    case explainError
}

enum AIActionResult: Sendable, Equatable {
    case success(String) // must never be logged at any level — see production-readiness.md §4.1
    case failure(AIActionError)
}

enum AIActionError: Sendable, Equatable {
    case licenseRequired
    case networkUnreachable
    case providerRateLimit
    case providerAuthFailed
    case clipboardEmpty
    case clipboardAccessDenied
}

struct FileShelfItem: Sendable, Equatable, Identifiable {
    let id: UUID
    let url: URL
    let name: String
}

enum LicenseState: Sendable, Equatable {
    case unlicensed
    case trial(daysRemaining: Int)
    case licensed(tier: String)
    case offlineGrace(daysRemaining: Int)
    case expired
}
