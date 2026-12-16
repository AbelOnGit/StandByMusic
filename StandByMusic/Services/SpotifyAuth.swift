import AuthenticationServices
import CryptoKit
import Foundation
import Security
import UIKit

struct SpotifyAuthorizationCode {
    let code: String
    let verifier: String
}

enum SpotifyAuthError: LocalizedError {
    case invalidClientID
    case couldNotCreateURL
    case couldNotStartSession
    case cancelled
    case missingAuthorizationCode
    case stateMismatch
    case authorizationDenied(String)

    var errorDescription: String? {
        switch self {
        case .invalidClientID:
            return "Enter a Spotify Client ID before signing in."
        case .couldNotCreateURL:
            return "Could not create the Spotify sign-in URL."
        case .couldNotStartSession:
            return "Could not open Spotify sign-in."
        case .cancelled:
            return "Spotify sign-in was cancelled."
        case .missingAuthorizationCode:
            return "Spotify did not return an authorization code."
        case .stateMismatch:
            return "Spotify sign-in could not be verified. Please try again."
        case .authorizationDenied(let message):
            return "Spotify sign-in failed: \(message)"
        }
    }
}

@MainActor
final class SpotifyAuth: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?
    private var pendingState: String?
    private var pendingVerifier: String?
    private var continuation: CheckedContinuation<SpotifyAuthorizationCode, Error>?

    func authorize(clientID: String) async throws -> SpotifyAuthorizationCode {
        guard !clientID.isEmpty, clientID != Config.spotifyClientID else {
            throw SpotifyAuthError.invalidClientID
        }

        let verifier = Self.randomString(count: 64)
        let state = Self.randomString(count: 16)
        let challengeData = SHA256.hash(data: Data(verifier.utf8))
        let challenge = Data(challengeData)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        guard
            let authorizeURL = URL(string: "https://accounts.spotify.com/authorize"),
            var components = URLComponents(url: authorizeURL, resolvingAgainstBaseURL: false)
        else {
            throw SpotifyAuthError.couldNotCreateURL
        }

        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "scope", value: Config.spotifyScopes),
            URLQueryItem(name: "redirect_uri", value: Config.redirectURI),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "state", value: state)
        ]
        guard let url = components.url else {
            throw SpotifyAuthError.couldNotCreateURL
        }

        return try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<SpotifyAuthorizationCode, Error>) in
            self.continuation = continuation
            self.pendingState = state
            self.pendingVerifier = verifier

            let authenticationSession = ASWebAuthenticationSession(
                url: url,
                callbackURLScheme: Config.callbackScheme
            ) { [weak self] callbackURL, error in
                Task { @MainActor in
                    self?.complete(callbackURL: callbackURL, error: error)
                }
            }
            authenticationSession.presentationContextProvider = self
            authenticationSession.prefersEphemeralWebBrowserSession = false
            self.session = authenticationSession

            if !authenticationSession.start() {
                self.finish(.failure(SpotifyAuthError.couldNotStartSession))
            }
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let keyWindow = scenes
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
        return keyWindow ?? UIWindow(frame: .zero)
    }

    private func complete(callbackURL: URL?, error: Error?) {
        if let error {
            let authError = error as? ASWebAuthenticationSessionError
            if authError?.code == .canceledLogin {
                finish(.failure(SpotifyAuthError.cancelled))
            } else {
                finish(.failure(error))
            }
            return
        }
        guard let callbackURL else {
            finish(.failure(SpotifyAuthError.missingAuthorizationCode))
            return
        }

        let queryItems = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let returnedState = queryItems.first(where: { $0.name == "state" })?.value
        guard let pendingState, returnedState == pendingState else {
            finish(.failure(SpotifyAuthError.stateMismatch))
            return
        }
        if let denial = queryItems.first(where: { $0.name == "error" })?.value {
            finish(.failure(SpotifyAuthError.authorizationDenied(denial)))
            return
        }
        guard
            let code = queryItems.first(where: { $0.name == "code" })?.value,
            let verifier = pendingVerifier
        else {
            finish(.failure(SpotifyAuthError.missingAuthorizationCode))
            return
        }
        finish(.success(SpotifyAuthorizationCode(code: code, verifier: verifier)))
    }

    private func finish(_ result: Result<SpotifyAuthorizationCode, Error>) {
        let continuation = self.continuation
        self.continuation = nil
        self.pendingState = nil
        self.pendingVerifier = nil
        self.session = nil
        continuation?.resume(with: result)
    }

    private static func randomString(count: Int) -> String {
        let characters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        var generator = SystemRandomNumberGenerator()
        var output = String()
        output.reserveCapacity(count)
        for _ in 0..<count {
            let index = Int.random(in: 0..<characters.count, using: &generator)
            output.append(characters[index])
        }
        return output
    }
}
