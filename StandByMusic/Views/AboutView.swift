import SwiftUI

struct AboutView: View {
    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "music.note.list")
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(Color(red: 0.48, green: 0.80, blue: 0.61))
                    .padding(.top, 20)

                VStack(spacing: 6) {
                    Text("StandBy Music")
                        .font(.system(size: 25, weight: .bold))
                    Text("Version \(appVersion)")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Text("Made by Abel")
                    .font(.system(size: 17, weight: .semibold))

                if let profileURL = URL(string: "https://github.com/AbelOnGit") {
                    Link(destination: profileURL) {
                        Label("GitHub · AbelOnGit", systemImage: "arrow.up.right.square")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(.white.opacity(0.12), in: Capsule())
                    }
                }

                Text("StandBy Music is not affiliated with, endorsed by, or sponsored by Apple Inc. or Spotify AB.")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
                    .padding(.top, 8)
            }
            .frame(maxWidth: .infinity)
            .padding(28)
        }
        .background {
            LinearGradient(
                colors: [Color(red: 0.12, green: 0.025, blue: 0.08), Color(red: 0.045, green: 0.025, blue: 0.08)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }
}
