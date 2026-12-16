import Combine
import Foundation
import UIKit

@MainActor
final class NowPlayingStore: ObservableObject {
    @Published private(set) var state: NowPlayingState
    @Published private(set) var isSpotifyLoggedIn = false
    @Published private(set) var tokenExists = false
    @Published private(set) var isAuthenticating = false
    @Published var loginError: String?
    @Published private(set) var toastMessage: String?
    @Published private(set) var tokenExpiryDate: Date?
    @Published private(set) var lastSpotifyStatusCode: Int?
    @Published private(set) var lastSpotifyStatusDate: Date?
    @Published private(set) var lastSpotifyError: String?
    @Published private(set) var appleMusicAuthorization = "Not determined"
    @Published private(set) var volumeButtonTaps = 0
    @Published private(set) var outputButtonTaps = 0
    @Published private(set) var lastTouchTime = Date()

    private let spotify = SpotifyClient()
    private let appleMusic = AppleMusicSource()
    private var spotifyState: NowPlayingState?
    private var appleMusicState: NowPlayingState?
    private var cachedState: NowPlayingState?
    private var timer: Timer?
    private var hasStarted = false
    private var isPolling = false
    private var ignorePollResultsUntil = Date.distantPast
    private var toastID = UUID()
    private var lastArtworkURLAttempted: URL?
    private let cacheKey = "lastNowPlayingTrack"
    private let cachedArtworkFilename = "lastArtwork.jpg"

    init() {
        let cached = Self.loadCachedTrack()
        cachedState = cached
        state = cached ?? NowPlayingState.idle()
        appleMusicAuthorization = appleMusic.authorizationDescription

        if let currentAppleState = appleMusic.currentState() {
            appleMusicState = currentAppleState
            if cached == nil {
                state = currentAppleState
            }
        }

        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.poll()
            }
        }
    }

    func start() async {
        guard !hasStarted else {
            return
        }
        hasStarted = true
        await spotify.restoreSession(clientID: Config.effectiveClientID)
        updateDebugValues()
        await appleMusic.requestAuthorizationIfNeeded()
        appleMusicAuthorization = appleMusic.authorizationDescription
        appleMusicState = appleMusic.currentState()
        await poll()
    }

    func sceneBecameActive() {
        Task { @MainActor [weak self] in
            await self?.poll()
        }
    }

    func logInToSpotify() async {
        guard !isAuthenticating else {
            return
        }
        loginError = nil
        isAuthenticating = true
        defer {
            isAuthenticating = false
            updateDebugValues()
        }
        do {
            try await spotify.authorize(clientID: Config.effectiveClientID)
            isSpotifyLoggedIn = true
            tokenExists = true
            await poll()
        } catch {
            loginError = error.localizedDescription
        }
    }

    func logOutOfSpotify() {
        do {
            try spotify.logout()
            spotifyState = nil
            isSpotifyLoggedIn = false
            tokenExists = false
            tokenExpiryDate = nil
            lastSpotifyError = nil
            chooseVisibleState()
        } catch {
            isSpotifyLoggedIn = spotify.isLoggedIn
            tokenExists = spotify.isLoggedIn
            tokenExpiryDate = spotify.tokenExpiryDate
            lastSpotifyError = error.localizedDescription
            chooseVisibleState()
        }
    }

    func togglePlayPause() {
        guard state.source != .idle else {
            return
        }
        let currentPosition = state.displayedPosition()
        var updated = state
        updated.positionMs = currentPosition
        updated.positionTimestamp = Date()
        updated.isPlaying.toggle()
        state = updated
        ignorePollResultsUntil = Date().addingTimeInterval(1.5)

        switch updated.source {
        case .idle, .cache:
            return
        case .appleMusic:
            if updated.isPlaying {
                appleMusic.play()
            } else {
                appleMusic.pause()
            }
        case .spotify:
            sendSpotifyCommand(updated.isPlaying ? .play : .pause)
        }
    }

    func next() {
        guard state.source != .idle else {
            return
        }
        moveOptimisticallyToStart()
        switch state.source {
        case .idle, .cache:
            return
        case .appleMusic:
            appleMusic.next()
        case .spotify:
            sendSpotifyCommand(.next)
        }
    }

    func previous() {
        guard state.source != .idle else {
            return
        }
        moveOptimisticallyToStart()
        switch state.source {
        case .idle, .cache:
            return
        case .appleMusic:
            appleMusic.previous()
        case .spotify:
            sendSpotifyCommand(.previous)
        }
    }

    func seek(to positionMs: Int) {
        guard state.source != .idle else {
            return
        }
        let position = min(max(0, positionMs), max(0, state.durationMs))
        var updated = state
        updated.positionMs = position
        updated.positionTimestamp = Date()
        state = updated
        ignorePollResultsUntil = Date().addingTimeInterval(1.5)

        switch updated.source {
        case .idle, .cache:
            return
        case .appleMusic:
            appleMusic.seek(to: position)
        case .spotify:
            sendSpotifyCommand(.seek(position))
        }
    }

    func recordTouch() {
        lastTouchTime = Date()
    }

    func recordVolumeButtonTap() {
        volumeButtonTaps += 1
        recordTouch()
    }

    func recordOutputButtonTap() {
        outputButtonTaps += 1
        recordTouch()
    }

    func debugInformation(volume: Float, outputName: String, outputKind: AudioRouteKind) -> String {
        let expiry = tokenExpiryDate.map(Self.formatDate) ?? "none"
        let status: String
        if let code = lastSpotifyStatusCode {
            let date = lastSpotifyStatusDate.map(Self.formatDate) ?? "unknown time"
            status = "\(code) at \(date)"
        } else {
            status = "none"
        }
        return [
            "Active source: \(state.source.rawValue)",
            "Spotify logged in: \(isSpotifyLoggedIn ? "yes" : "no")",
            "Spotify token exists: \(tokenExists ? "yes" : "no")",
            "Token expiry: \(expiry)",
            "Last Spotify HTTP status: \(status)",
            "Last error: \(lastSpotifyError ?? "none")",
            "Polling interval: 1.0 seconds",
            "Apple Music authorization: \(appleMusicAuthorization)",
            "Spotify Client ID: \(Config.hasConfiguredClientID ? "configured" : "placeholder")",
            "Volume: \(Int(volume * 100))%",
            "Output: \(outputName) (\(outputKind.rawValue))",
            "Volume button taps: \(volumeButtonTaps)",
            "Output button taps: \(outputButtonTaps)",
            "Last touch: \(Self.formatDate(lastTouchTime))"
        ].joined(separator: "\n")
    }

    func showToast(_ message: String) {
        toastID = UUID()
        let currentID = toastID
        toastMessage = message
        Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: 2_500_000_000)
            } catch {
                return
            }
            guard let self, self.toastID == currentID else {
                return
            }
            self.toastMessage = nil
        }
    }

    private func poll() async {
        guard !isPolling else {
            return
        }
        isPolling = true
        defer {
            isPolling = false
            updateDebugValues()
        }

        if spotify.isLoggedIn && !spotify.isRateLimited {
            if let pollResult = await spotify.fetchPlayback(clientID: Config.effectiveClientID) {
                switch pollResult {
                case .noContent:
                    spotifyState = nil
                case .playback(let playback):
                    if let item = playback.item {
                        guard
                            let cleanTitle = item.name?.trimmingCharacters(in: .whitespacesAndNewlines),
                            !cleanTitle.isEmpty
                        else {
                            spotifyState = nil
                            break
                        }

                        let artworkURL = item.artworkURL
                        var artwork: UIImage?
                        if artworkURL == lastArtworkURLAttempted {
                            artwork = spotifyState?.artworkImage
                        } else {
                            lastArtworkURLAttempted = artworkURL
                            if let artworkURL {
                                artwork = await spotify.downloadArtwork(at: artworkURL)
                            }
                        }
                        let duration = max(0, item.durationMs ?? 0)
                        spotifyState = NowPlayingState(
                            title: cleanTitle,
                            artist: item.displayArtist.trimmingCharacters(in: .whitespacesAndNewlines),
                            artworkImage: artwork,
                            artworkURL: artworkURL,
                            durationMs: duration,
                            positionMs: min(duration, max(0, playback.progressMs)),
                            positionTimestamp: Date(),
                            isPlaying: playback.isPlaying,
                            source: .spotify,
                            dominantColor: ArtworkColor.dominantColor(from: artwork)
                        )
                    } else if var previous = spotifyState, Self.hasUsableTitle(previous.title) {
                        previous.positionMs = previous.displayedPosition()
                        previous.positionTimestamp = Date()
                        previous.isPlaying = false
                        spotifyState = previous
                    }
                }
            }
        } else if !spotify.isLoggedIn {
            spotifyState = nil
        }

        appleMusicState = appleMusic.currentState()
        appleMusicAuthorization = appleMusic.authorizationDescription
        if Date() >= ignorePollResultsUntil {
            chooseVisibleState()
        }
    }

    private func chooseVisibleState() {
        let selected: NowPlayingState?
        if let spotifyState, spotifyState.isPlaying, Self.hasUsableTitle(spotifyState.title) {
            selected = spotifyState
        } else if let appleMusicState, appleMusicState.isPlaying, Self.hasUsableTitle(appleMusicState.title) {
            selected = appleMusicState
        } else if let spotifyState, Self.hasUsableTitle(spotifyState.title) {
            selected = spotifyState
        } else if let appleMusicState, Self.hasUsableTitle(appleMusicState.title) {
            selected = appleMusicState
        } else {
            selected = cachedState
        }

        if let selected {
            state = selected
            if selected.source == .spotify || selected.source == .appleMusic {
                cacheTrackIfNeeded(selected)
            }
        } else {
            state = NowPlayingState.idle()
        }
    }

    private func cacheTrackIfNeeded(_ track: NowPlayingState) {
        guard Self.hasUsableTitle(track.title) else {
            return
        }
        let identity = [track.title, track.artist, track.artworkURL?.absoluteString ?? ""].joined(separator: "\u{1F}")
        let existing = UserDefaults.standard.string(forKey: "\(cacheKey).identity")
        guard identity != existing else {
            updateMemoryCache(from: track)
            return
        }

        let dominant = track.dominantColor ?? ArtworkColor.dominantColor(from: track.artworkImage)
        UserDefaults.standard.set(track.title, forKey: "\(cacheKey).title")
        UserDefaults.standard.set(track.artist, forKey: "\(cacheKey).artist")
        UserDefaults.standard.set(track.durationMs, forKey: "\(cacheKey).durationMs")
        UserDefaults.standard.set(track.positionMs, forKey: "\(cacheKey).positionMs")
        UserDefaults.standard.set(track.source.rawValue, forKey: "\(cacheKey).source")
        UserDefaults.standard.set(track.artworkURL?.absoluteString ?? "", forKey: "\(cacheKey).artworkURL")
        UserDefaults.standard.set(ArtworkColor.rgbComponents(from: dominant), forKey: "\(cacheKey).dominantRGB")
        UserDefaults.standard.set(identity, forKey: "\(cacheKey).identity")

        if let artwork = track.artworkImage, let jpeg = Self.jpegData(for: artwork) {
            do {
                try jpeg.write(to: Self.cachedArtworkURL(), options: .atomic)
            } catch {
                lastSpotifyError = "Could not save cached artwork: \(error.localizedDescription)"
            }
        } else if track.artworkImage == nil {
            do {
                if FileManager.default.fileExists(atPath: Self.cachedArtworkURL().path) {
                    try FileManager.default.removeItem(at: Self.cachedArtworkURL())
                }
            } catch {
                lastSpotifyError = "Could not clear cached artwork: \(error.localizedDescription)"
            }
        }
        var cached = track
        cached.dominantColor = dominant
        updateMemoryCache(from: cached)
    }

    private func updateMemoryCache(from track: NowPlayingState) {
        var cached = track
        cached.source = .cache
        cached.positionMs = track.displayedPosition()
        cached.positionTimestamp = Date()
        cached.isPlaying = false
        cachedState = cached
    }

    private func moveOptimisticallyToStart() {
        var updated = state
        updated.positionMs = 0
        updated.positionTimestamp = Date()
        state = updated
        ignorePollResultsUntil = Date().addingTimeInterval(1.5)
    }

    private func sendSpotifyCommand(_ command: SpotifyCommand) {
        Task { @MainActor [weak self] in
            guard let self else {
                return
            }
            if let message = await self.spotify.send(command, clientID: Config.effectiveClientID) {
                self.showToast(message)
            }
            self.updateDebugValues()
        }
    }

    private func updateDebugValues() {
        isSpotifyLoggedIn = spotify.isLoggedIn
        tokenExists = spotify.isLoggedIn
        tokenExpiryDate = spotify.tokenExpiryDate
        lastSpotifyStatusCode = spotify.lastStatusCode
        lastSpotifyStatusDate = spotify.lastStatusDate
        lastSpotifyError = spotify.lastError ?? lastSpotifyError
    }

    private static func loadCachedTrack() -> NowPlayingState? {
        let defaults = UserDefaults.standard
        guard
            let title = defaults.string(forKey: "lastNowPlayingTrack.title")?.trimmingCharacters(in: .whitespacesAndNewlines),
            !title.isEmpty
        else {
            return nil
        }
        let artist = defaults.string(forKey: "lastNowPlayingTrack.artist") ?? ""
        let artworkURLString = defaults.string(forKey: "lastNowPlayingTrack.artworkURL") ?? ""
        let artworkURL = artworkURLString.isEmpty ? nil : URL(string: artworkURLString)
        let image = UIImage(contentsOfFile: cachedArtworkURL().path)
        let rgb = defaults.array(forKey: "lastNowPlayingTrack.dominantRGB") as? [Double] ?? []
        let dominant = ArtworkColor.color(fromRGB: rgb)
        return NowPlayingState(
            title: title,
            artist: artist,
            artworkImage: image,
            artworkURL: artworkURL,
            durationMs: max(0, defaults.integer(forKey: "lastNowPlayingTrack.durationMs")),
            positionMs: max(0, defaults.integer(forKey: "lastNowPlayingTrack.positionMs")),
            positionTimestamp: Date(),
            isPlaying: false,
            source: .cache,
            dominantColor: dominant
        )
    }

    private static func cachedArtworkURL() -> URL {
        let cacheDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return cacheDirectory.appendingPathComponent("lastArtwork.jpg")
    }

    private static func jpegData(for image: UIImage) -> Data? {
        let longestSide = max(image.size.width, image.size.height)
        guard longestSide > 0 else {
            return nil
        }
        let scale = min(1, 800 / longestSide)
        let targetSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: 0.8)
    }

    private static func hasUsableTitle(_ title: String) -> Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        return formatter.string(from: date)
    }
}
