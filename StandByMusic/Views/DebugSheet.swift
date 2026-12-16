import SwiftUI
import UIKit

struct DebugSheet: View {
    @ObservedObject var store: NowPlayingStore
    let currentPage: String
    let pageWidth: CGFloat
    let screenWidth: CGFloat
    let horizontalOffset: CGFloat
    @EnvironmentObject private var volumeController: VolumeController
    @EnvironmentObject private var routeObserver: AudioRouteObserver
    @Environment(\.dismiss) private var dismiss
    @State private var didCopy = false

    var body: some View {
        NavigationStack {
            List {
                debugRow("Current page", currentPage)
                debugRow("Page width", Self.formatPoints(pageWidth))
                debugRow("Screen width", Self.formatPoints(screenWidth))
                debugRow("Horizontal offset (music page X)", Self.formatPoints(horizontalOffset))
                debugRow("Active source", store.state.source.rawValue)
                debugRow("Spotify logged in", store.isSpotifyLoggedIn ? "Yes" : "No")
                debugRow("Token exists", store.tokenExists ? "Yes" : "No")
                debugRow("Token expiry", store.tokenExpiryDate.map(Self.formatDate) ?? "None")
                let status = store.lastSpotifyStatusCode.map { String($0) } ?? "None"
                let statusTime = store.lastSpotifyStatusDate.map(Self.formatDate) ?? "No time"
                debugRow("Last Spotify HTTP status", "\(status) · \(statusTime)")
                debugRow("Last error", store.lastSpotifyError ?? "None")
                debugRow("Polling interval", "1.0 seconds")
                debugRow("Apple Music authorization", store.appleMusicAuthorization)
                debugRow("Spotify Client ID", Config.hasConfiguredClientID ? "Configured" : "Placeholder")
                debugRow("Volume", "\(Int(volumeController.volume * 100))%")
                debugRow("Output", "\(routeObserver.currentName) (\(routeObserver.kind.rawValue))")
                debugRow("Volume button taps", "\(store.volumeButtonTaps)")
                debugRow("Output button taps", "\(store.outputButtonTaps)")
                debugRow("Last touch", Self.formatDate(store.lastTouchTime))

                NavigationLink {
                    AboutView()
                } label: {
                    Label("About StandBy Music", systemImage: "info.circle")
                }

                Button("Log out of Spotify", role: .destructive) {
                    store.logOutOfSpotify()
                }
                Button(didCopy ? "Copied debug info" : "Copy debug info") {
                    UIPasteboard.general.string = store.debugInformation(
                        volume: volumeController.volume,
                        outputName: routeObserver.currentName,
                        outputKind: routeObserver.kind
                    )
                    didCopy = true
                }
            }
            .navigationTitle("Debug")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func debugRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .multilineTextAlignment(.trailing)
                .lineLimit(3)
                .minimumScaleFactor(1.0)
        }
    }

    private static func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        return formatter.string(from: date)
    }

    private static func formatPoints(_ points: CGFloat) -> String {
        String(format: "%.1f pt", Double(points))
    }
}
