import UIKit

enum NowPlayingSource: String {
    case spotify
    case appleMusic
    case cache
    case idle
}

struct NowPlayingState {
    var title: String
    var artist: String
    var artworkImage: UIImage?
    var artworkURL: URL?
    var durationMs: Int
    var positionMs: Int
    var positionTimestamp: Date
    var isPlaying: Bool
    var source: NowPlayingSource
    var dominantColor: UIColor?

    func displayedPosition(at date: Date = Date()) -> Int {
        let elapsed = isPlaying ? Int(max(0, date.timeIntervalSince(positionTimestamp) * 1_000)) : 0
        return min(max(0, durationMs), max(0, positionMs + elapsed))
    }

    static func idle() -> NowPlayingState {
        NowPlayingState(
            title: "Nothing playing",
            artist: "Start music in Spotify or Apple Music",
            artworkImage: nil,
            artworkURL: nil,
            durationMs: 0,
            positionMs: 0,
            positionTimestamp: Date(),
            isPlaying: false,
            source: .idle,
            dominantColor: nil
        )
    }
}
