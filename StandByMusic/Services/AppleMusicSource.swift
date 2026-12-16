import Foundation
import MediaPlayer
import UIKit

@MainActor
final class AppleMusicSource {
    private let player = MPMusicPlayerController.systemMusicPlayer
    private var artworkItemID: MPMediaEntityPersistentID?
    private var cachedArtwork: UIImage?
    private var isGeneratingNotifications = false

    var isAuthorized: Bool {
        MPMediaLibrary.authorizationStatus() == .authorized
    }

    var authorizationDescription: String {
        switch MPMediaLibrary.authorizationStatus() {
        case .authorized:
            return "Authorized"
        case .denied:
            return "Denied"
        case .restricted:
            return "Restricted"
        case .notDetermined:
            return "Not determined"
        @unknown default:
            return "Unknown"
        }
    }

    func requestAuthorizationIfNeeded() async {
        guard MPMediaLibrary.authorizationStatus() == .notDetermined else {
            beginPlaybackNotificationsIfNeeded()
            return
        }
        let status = await withCheckedContinuation {
            (continuation: CheckedContinuation<MPMediaLibraryAuthorizationStatus, Never>) in
            MPMediaLibrary.requestAuthorization { result in
                continuation.resume(returning: result)
            }
        }
        if status == .authorized {
            beginPlaybackNotificationsIfNeeded()
        }
    }

    func currentState() -> NowPlayingState? {
        guard
            isAuthorized,
            let item = player.nowPlayingItem,
            let itemTitle = item.title?.trimmingCharacters(in: .whitespacesAndNewlines),
            !itemTitle.isEmpty
        else {
            return nil
        }

        if artworkItemID != item.persistentID {
            artworkItemID = item.persistentID
            cachedArtwork = item.artwork?.image(at: CGSize(width: 800, height: 800))
        }

        let duration = max(0, Int(item.playbackDuration * 1_000))
        let position = max(0, Int(player.currentPlaybackTime * 1_000))
        return NowPlayingState(
            title: itemTitle,
            artist: item.artist?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
            artworkImage: cachedArtwork,
            artworkURL: nil,
            durationMs: duration,
            positionMs: min(duration, position),
            positionTimestamp: Date(),
            isPlaying: player.playbackState == .playing,
            source: .appleMusic,
            dominantColor: ArtworkColor.dominantColor(from: cachedArtwork)
        )
    }

    func play() {
        player.play()
    }

    func pause() {
        player.pause()
    }

    func next() {
        player.skipToNextItem()
    }

    func previous() {
        player.skipToPreviousItem()
    }

    func seek(to positionMs: Int) {
        player.currentPlaybackTime = TimeInterval(max(0, positionMs)) / 1_000
    }

    private func beginPlaybackNotificationsIfNeeded() {
        guard isAuthorized, !isGeneratingNotifications else {
            return
        }
        player.beginGeneratingPlaybackNotifications()
        isGeneratingNotifications = true
    }
}
