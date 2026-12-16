import Foundation

enum Config {
    static let spotifyClientID = "PASTE_YOUR_CLIENT_ID_HERE"
    static let redirectURI = "standbymusic://callback"
    static let callbackScheme = "standbymusic"
    static let spotifyScopes = "user-read-playback-state user-modify-playback-state user-read-currently-playing"
    static let clientIDOverrideKey = "spotifyClientIDOverride"

    static var effectiveClientID: String {
        let saved = UserDefaults.standard.string(forKey: clientIDOverrideKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if let saved, !saved.isEmpty {
            return saved
        }
        return spotifyClientID
    }

    static var hasConfiguredClientID: Bool {
        effectiveClientID != spotifyClientID && !effectiveClientID.isEmpty
    }
}
