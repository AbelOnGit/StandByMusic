import SwiftUI
import UIKit

struct LoginView: View {
    @ObservedObject var store: NowPlayingStore
    let onSkip: () -> Void
    let onSuccess: () -> Void

    @State private var clientIDDraft = ""
    @State private var hasClientID = Config.hasConfiguredClientID
    @State private var clientIDError: String?
    @State private var isGuideExpanded = false
    @State private var didCopyRedirectURI = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.20, green: 0.025, blue: 0.09),
                    Color(red: 0.08, green: 0.025, blue: 0.12)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    Text("StandBy Music")
                        .font(.system(size: 36, weight: .heavy, design: .default))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(1.0)

                    if !hasClientID {
                        TextField("Paste your Spotify Client ID", text: $clientIDDraft)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.asciiCapable)
                            .textFieldStyle(.roundedBorder)
                            .frame(maxWidth: 420)

                        Button("Save") {
                            saveClientID()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 29 / 255, green: 185 / 255, blue: 84 / 255))
                        .disabled(clientIDDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                        clientIDGuide
                            .frame(maxWidth: 560, alignment: .leading)
                    } else if store.isAuthenticating {
                        ProgressView("Connecting to Spotify…")
                            .tint(.white)
                            .foregroundStyle(.white)
                    } else {
                        Button {
                            Task {
                                await store.logInToSpotify()
                                if store.isSpotifyLoggedIn {
                                    onSuccess()
                                }
                            }
                        } label: {
                            Text("Log in with Spotify")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(minWidth: 260)
                                .padding(.vertical, 15)
                                .background(Color(red: 29 / 255, green: 185 / 255, blue: 84 / 255), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if let clientIDError {
                        Text(clientIDError)
                            .foregroundStyle(.red.opacity(0.9))
                            .font(.system(size: 14, weight: .medium))
                            .lineLimit(2)
                            .minimumScaleFactor(1.0)
                    }

                    if let loginError = store.loginError {
                        Text(loginError)
                            .foregroundStyle(.white.opacity(0.9))
                            .font(.system(size: 14, weight: .medium))
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .minimumScaleFactor(1.0)
                            .frame(maxWidth: 440)
                    }

                    Button("Use Apple Music only", action: onSkip)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.75))
                        .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity)
                .padding(24)
            }
        }
    }

    private var clientIDGuide: some View {
        DisclosureGroup("How do I get a Client ID?", isExpanded: $isGuideExpanded) {
            VStack(alignment: .leading, spacing: 9) {
                guideStep(1, "Go to developer.spotify.com/dashboard and log in with your Spotify account.")
                guideStep(2, "Click Create app.")
                guideStep(3, "Give it any name and description, such as StandBy Music.")
                guideStep(4, "In Redirect URIs, enter the exact address below and add it. Later, find this under Basic Information > Edit > Redirect URIs.")

                HStack(spacing: 10) {
                    Text(Config.redirectURI)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .textSelection(.enabled)
                        .foregroundStyle(.white)
                    Spacer(minLength: 0)
                    Button {
                        UIPasteboard.general.string = Config.redirectURI
                        didCopyRedirectURI = true
                    } label: {
                        Label(didCopyRedirectURI ? "Copied" : "Copy", systemImage: didCopyRedirectURI ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(.white.opacity(0.85))
                }
                .padding(10)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                guideStep(5, "Accept the Developer Terms and Design Guidelines, then click Save. New apps start on Spotify's Personal Web API tier. If the dashboard asks which API to use, choose Web API.")
                guideStep(6, "Open the app overview and copy the Client ID. The Client Secret is not needed; never enter or share it.")
                guideStep(7, "The app owner is allowed automatically. To let another account sign in, open User Management and add that account's full name and Spotify email address exactly.")
                guideStep(8, "Return to StandBy Music, paste the Client ID, tap Save, then tap Log in with Spotify.")

                Text("Personal tier: the owner plus up to 5 added users; up to 25 apps per developer account. The owner needs Spotify Premium, and Spotify playback control requires Premium. Personal tier is for non-commercial projects.")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)

                if let docsURL = URL(string: "https://developer.spotify.com/documentation/web-api/concepts/apps") {
                    Link("Spotify's official app setup guide", destination: docsURL)
                        .font(.system(size: 12, weight: .semibold))
                        .tint(Color(red: 0.48, green: 0.82, blue: 0.62))
                }
            }
            .padding(.top, 10)
        }
        .font(.system(size: 14, weight: .semibold))
        .tint(Color(red: 0.48, green: 0.82, blue: 0.62))
        .padding(14)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func guideStep(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\(number).")
                .fontWeight(.bold)
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: 20, alignment: .leading)
            Text(text)
                .fontWeight(.regular)
                .foregroundStyle(.white.opacity(0.78))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 12))
    }

    private func saveClientID() {
        let cleaned = clientIDDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, cleaned != Config.spotifyClientID else {
            clientIDError = "Paste a valid Spotify Client ID."
            return
        }
        UserDefaults.standard.set(cleaned, forKey: Config.clientIDOverrideKey)
        hasClientID = true
        clientIDError = nil
        store.loginError = nil
    }
}
