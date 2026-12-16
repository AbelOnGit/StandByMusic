import Foundation
import UIKit

struct SpotifyPlayback {
    let isPlaying: Bool
    let progressMs: Int
    let item: SpotifyItem?
}

enum SpotifyPlaybackPoll {
    case noContent
    case playback(SpotifyPlayback)
}

struct SpotifyItem: Decodable {
    let name: String?
    let durationMs: Int?
    let type: String?
    let artists: [SpotifyArtist]?
    let album: SpotifyAlbum?
    let images: [SpotifyImage]?
    let show: SpotifyShow?
    let publisher: String?

    enum CodingKeys: String, CodingKey {
        case name
        case durationMs = "duration_ms"
        case type
        case artists
        case album
        case images
        case show
        case publisher
    }

    var displayArtist: String {
        if type == "episode" {
            return show?.name ?? publisher ?? ""
        }
        return artists?.compactMap(\.name).joined(separator: ", ") ?? ""
    }

    var artworkURL: URL? {
        let availableImages = album?.images ?? images ?? []
        let usableImages = availableImages.filter { $0.url != nil }
        let imageWithWidth = usableImages.filter { $0.width != nil }
        let selected = imageWithWidth.max { ($0.width ?? 0) < ($1.width ?? 0) }
            ?? usableImages.first
        guard let urlString = selected?.url else {
            return nil
        }
        return URL(string: urlString)
    }
}

struct SpotifyArtist: Decodable {
    let name: String?
}

struct SpotifyAlbum: Decodable {
    let images: [SpotifyImage]?
}

struct SpotifyImage: Decodable {
    let url: String?
    let width: Int?
}

struct SpotifyShow: Decodable {
    let name: String?
}

@MainActor
final class SpotifyClient {
    private struct Credentials: Codable {
        let accessToken: String
        let refreshToken: String
        let expiryDate: Date
    }

    private struct TokenResponse: Decodable {
        let accessToken: String?
        let refreshToken: String?
        let expiresIn: Int?
        let error: String?
        let errorDescription: String?

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case refreshToken = "refresh_token"
            case expiresIn = "expires_in"
            case error
            case errorDescription = "error_description"
        }
    }

    private struct PlaybackResponse: Decodable {
        let isPlaying: Bool?
        let progressMs: Int?
        let item: SpotifyItem?

        enum CodingKeys: String, CodingKey {
            case isPlaying = "is_playing"
            case progressMs = "progress_ms"
            case item
        }
    }

    private enum RequestResult {
        case response(Data, Int, HTTPURLResponse)
        case noResponse(Int, String)
        case unavailable
    }

    private var credentials: Credentials?
    private let auth = SpotifyAuth()
    private let artworkCache = NSCache<NSURL, UIImage>()

    private(set) var lastStatusCode: Int?
    private(set) var lastStatusDate: Date?
    private(set) var lastError: String?
    private(set) var retryAfterDate: Date?

    var isLoggedIn: Bool {
        credentials != nil
    }

    var tokenExpiryDate: Date? {
        credentials?.expiryDate
    }

    var isRateLimited: Bool {
        if let retryAfterDate {
            return Date() < retryAfterDate
        }
        return false
    }

    func restoreSession(clientID: String) async {
        do {
            guard let data = try Keychain.read(account: "spotifyTokens") else {
                credentials = nil
                return
            }
            let saved: Credentials
            do {
                saved = try JSONDecoder().decode(Credentials.self, from: data)
            } catch {
                credentials = nil
                lastError = "Stored Spotify tokens could not be read."
                do {
                    try Keychain.delete(account: "spotifyTokens")
                } catch {
                    lastError = error.localizedDescription
                }
                return
            }
            credentials = saved
            if saved.expiryDate.timeIntervalSinceNow < 60, Self.isConfiguredClientID(clientID) {
                _ = await refreshCredentials(clientID: clientID)
            }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func authorize(clientID: String) async throws {
        let authorization = try await auth.authorize(clientID: clientID)
        guard
            let tokenURL = URL(string: "https://accounts.spotify.com/api/token")
        else {
            throw SpotifyAuthError.couldNotCreateURL
        }

        var request = URLRequest(url: tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formEncoded([
            "grant_type": "authorization_code",
            "code": authorization.code,
            "redirect_uri": Config.redirectURI,
            "client_id": clientID,
            "code_verifier": authorization.verifier
        ])

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw SpotifyClientError.invalidResponse
        }
        record(httpResponse.statusCode)
        guard (200..<300).contains(httpResponse.statusCode) else {
            let tokenResponse = try? JSONDecoder().decode(TokenResponse.self, from: data)
            let message = tokenResponse?.errorDescription ?? tokenResponse?.error ?? "HTTP \(httpResponse.statusCode)"
            lastError = message
            throw SpotifyClientError.server(message)
        }
        guard
            let tokenResponse = try? JSONDecoder().decode(TokenResponse.self, from: data),
            let accessToken = tokenResponse.accessToken,
            let refreshToken = tokenResponse.refreshToken,
            let expiry = tokenResponse.expiresIn
        else {
            throw SpotifyClientError.invalidTokenResponse
        }
        try saveCredentials(
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresIn: expiry
        )
    }

    func logout() throws {
        credentials = nil
        retryAfterDate = nil
        do {
            try Keychain.delete(account: "spotifyTokens")
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            throw error
        }
    }

    func fetchPlayback(clientID: String) async -> SpotifyPlaybackPoll? {
        guard !isRateLimited else {
            return nil
        }
        guard let url = URL(string: "https://api.spotify.com/v1/me/player?additional_types=track,episode") else {
            lastError = "Could not create Spotify playback URL."
            return nil
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        switch await performAuthorized(request, clientID: clientID, mayRetryAfterUnauthorized: true) {
        case .response(let data, let status, _):
            guard status != 204, !data.isEmpty else {
                return .noContent
            }
            guard let playback = try? JSONDecoder().decode(PlaybackResponse.self, from: data) else {
                lastError = "Spotify returned playback data that could not be read."
                return nil
            }
            return .playback(
                SpotifyPlayback(
                    isPlaying: playback.isPlaying ?? false,
                    progressMs: max(0, playback.progressMs ?? 0),
                    item: playback.item
                )
            )
        case .noResponse:
            return nil
        case .unavailable:
            return nil
        }
    }

    func downloadArtwork(at url: URL) async -> UIImage? {
        let cacheKey = url as NSURL
        if let cached = artworkCache.object(forKey: cacheKey) {
            return cached
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let image = UIImage(data: data) else {
                return nil
            }
            artworkCache.setObject(image, forKey: cacheKey)
            return image
        } catch {
            return nil
        }
    }

    func send(_ command: SpotifyCommand, clientID: String) async -> String? {
        guard let request = command.makeRequest() else {
            lastError = "Could not create the Spotify control request."
            return nil
        }
        switch await performAuthorized(request, clientID: clientID, mayRetryAfterUnauthorized: true) {
        case .response(_, let status, _):
            if status == 403 {
                return "Controls need Spotify Premium"
            }
            if status == 404 {
                return "Open Spotify and start playing on this phone"
            }
            return nil
        case .noResponse(let status, let message):
            if status == 403 {
                return "Controls need Spotify Premium"
            }
            let lowerMessage = message.lowercased()
            if status == 404 && (lowerMessage.contains("no_active_device") || lowerMessage.contains("no active device")) {
                return "Open Spotify and start playing on this phone"
            }
            return nil
        case .unavailable:
            return nil
        }
    }

    private func performAuthorized(
        _ originalRequest: URLRequest,
        clientID: String,
        mayRetryAfterUnauthorized: Bool
    ) async -> RequestResult {
        guard var currentCredentials = credentials else {
            return .unavailable
        }

        if currentCredentials.expiryDate.timeIntervalSinceNow < 60, Self.isConfiguredClientID(clientID) {
            let refreshed = await refreshCredentials(clientID: clientID)
            if refreshed, let updated = credentials {
                currentCredentials = updated
            }
        }

        var request = originalRequest
        request.setValue("Bearer \(currentCredentials.accessToken)", forHTTPHeaderField: "Authorization")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                lastError = "Spotify returned an invalid HTTP response."
                return .unavailable
            }
            record(httpResponse.statusCode)
            if httpResponse.statusCode == 401, mayRetryAfterUnauthorized {
                let refreshed = await refreshCredentials(clientID: clientID)
                if refreshed {
                    return await performAuthorized(
                        originalRequest,
                        clientID: clientID,
                        mayRetryAfterUnauthorized: false
                    )
                }
                if credentials == nil {
                    return .unavailable
                }
            }
            if httpResponse.statusCode == 429 {
                let retryHeader = httpResponse.value(forHTTPHeaderField: "Retry-After")
                let seconds = retryHeader.flatMap { Double($0) } ?? 1
                retryAfterDate = Date().addingTimeInterval(max(1, seconds))
            }
            if !(200..<300).contains(httpResponse.statusCode) && httpResponse.statusCode != 204 {
                let message = String(data: data, encoding: .utf8) ?? "HTTP \(httpResponse.statusCode)"
                lastError = message
                return .noResponse(httpResponse.statusCode, message)
            }
            return .response(data, httpResponse.statusCode, httpResponse)
        } catch {
            lastError = error.localizedDescription
            return .unavailable
        }
    }

    private func refreshCredentials(clientID: String) async -> Bool {
        guard
            let currentCredentials = credentials,
            Self.isConfiguredClientID(clientID),
            let tokenURL = URL(string: "https://accounts.spotify.com/api/token")
        else {
            return false
        }

        var request = URLRequest(url: tokenURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Self.formEncoded([
            "grant_type": "refresh_token",
            "refresh_token": currentCredentials.refreshToken,
            "client_id": clientID
        ])

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                lastError = "Spotify returned an invalid token response."
                return false
            }
            record(httpResponse.statusCode)
            guard (200..<300).contains(httpResponse.statusCode) else {
                let decoded = try? JSONDecoder().decode(TokenResponse.self, from: data)
                if decoded?.error == "invalid_grant" {
                    do {
                        try logout()
                    } catch {
                        lastError = error.localizedDescription
                    }
                } else {
                    lastError = decoded?.errorDescription ?? decoded?.error ?? "HTTP \(httpResponse.statusCode)"
                }
                return false
            }
            guard
                let decoded = try? JSONDecoder().decode(TokenResponse.self, from: data),
                let accessToken = decoded.accessToken,
                let expiry = decoded.expiresIn
            else {
                lastError = "Spotify returned an incomplete token response."
                return false
            }
            try saveCredentials(
                accessToken: accessToken,
                refreshToken: decoded.refreshToken ?? currentCredentials.refreshToken,
                expiresIn: expiry
            )
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    private func saveCredentials(accessToken: String, refreshToken: String, expiresIn: Int) throws {
        let saved = Credentials(
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiryDate: Date().addingTimeInterval(TimeInterval(max(0, expiresIn)))
        )
        let data = try JSONEncoder().encode(saved)
        try Keychain.save(data, account: "spotifyTokens")
        credentials = saved
        lastError = nil
    }

    private func record(_ status: Int) {
        lastStatusCode = status
        lastStatusDate = Date()
    }

    private static func isConfiguredClientID(_ clientID: String) -> Bool {
        !clientID.isEmpty && clientID != Config.spotifyClientID
    }

    private static func formEncoded(_ values: [String: String]) -> Data {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let body = values.keys.sorted().compactMap { key -> String? in
            guard
                let encodedKey = key.addingPercentEncoding(withAllowedCharacters: allowed),
                let encodedValue = values[key]?.addingPercentEncoding(withAllowedCharacters: allowed)
            else {
                return nil
            }
            return "\(encodedKey)=\(encodedValue)"
        }.joined(separator: "&").replacingOccurrences(of: "%20", with: "+")
        return Data(body.utf8)
    }
}

enum SpotifyCommand {
    case play
    case pause
    case next
    case previous
    case seek(Int)

    func makeRequest() -> URLRequest? {
        let method: String
        let path: String
        var components = URLComponents(string: "https://api.spotify.com")

        switch self {
        case .play:
            method = "PUT"
            path = "/v1/me/player/play"
        case .pause:
            method = "PUT"
            path = "/v1/me/player/pause"
        case .next:
            method = "POST"
            path = "/v1/me/player/next"
        case .previous:
            method = "POST"
            path = "/v1/me/player/previous"
        case .seek(let positionMs):
            method = "PUT"
            path = "/v1/me/player/seek"
            components?.queryItems = [URLQueryItem(name: "position_ms", value: String(max(0, positionMs)))]
        }

        components?.path = path
        guard let url = components?.url else {
            return nil
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = Data()
        request.setValue("0", forHTTPHeaderField: "Content-Length")
        return request
    }
}

enum SpotifyClientError: LocalizedError {
    case invalidResponse
    case invalidTokenResponse
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Spotify returned an invalid response."
        case .invalidTokenResponse:
            return "Spotify returned an incomplete token response."
        case .server(let message):
            return message
        }
    }
}
