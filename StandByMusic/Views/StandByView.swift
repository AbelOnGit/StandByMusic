import SwiftUI
import UIKit

struct StandByView: View {
    @ObservedObject var store: NowPlayingStore
    let openLogin: () -> Void

    @State private var isDebugPresented = false
    @State private var isArtworkBouncing = false
    @StateObject private var clockPreferences = ClockPreferencesStore()
    @State private var isClockEditing = false
    @State private var musicPageHorizontalOffset: CGFloat = 0
    @AppStorage("standByLastPage") private var savedPage = StandByPage.music.rawValue

    private var selectedPage: Binding<Int> {
        Binding(
            get: { (StandByPage(rawValue: savedPage) ?? .music).tabIndex },
            set: { savedPage = StandByPage.page(forTabIndex: $0).rawValue }
        )
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height

            TabView(selection: selectedPage) {
                musicPage(width: width, height: height)
                    .frame(width: width, height: height)
                    .background(pageOffsetReader(tag: 0))
                    .tag(0)

                ClockPageView(store: store, preferences: clockPreferences, isEditing: $isClockEditing)
                    .frame(width: width, height: height)
                    .background(pageOffsetReader(tag: 1))
                    .tag(1)

                AboutView()
                    .frame(width: width, height: height)
                    .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(width: width, height: height)
            .coordinateSpace(name: "standByPager")
            .onPreferenceChange(StandByPageOffsetPreferenceKey.self) { offsets in
                musicPageHorizontalOffset = offsets[0] ?? 0
            }
        }
        .ignoresSafeArea()
        .onChange(of: savedPage) { _, page in
            if page != StandByPage.clock.rawValue {
                isClockEditing = false
            }
        }
    }

    private func pageOffsetReader(tag: Int) -> some View {
        GeometryReader { proxy in
            Color.clear.preference(
                key: StandByPageOffsetPreferenceKey.self,
                value: [tag: proxy.frame(in: .named("standByPager")).minX]
            )
        }
    }

    private func musicPage(width: CGFloat, height: CGFloat) -> some View {
        let artSide = min(height * 0.74, width * 0.36)
            let gap = width * 0.06
            let columnWidth = width * 0.39
            let groupWidth = artSide + gap + columnWidth
            let groupX = (width - groupWidth) / 2
            let columnX = groupX + artSide + gap
            let columnY = (height - artSide) / 2
            let dominant = store.state.dominantColor ?? ArtworkColor.dominantColor(from: store.state.artworkImage)
            let mutedTint = Color(uiColor: ArtworkColor.mutedTint(from: dominant))
            let lightTint = Color(uiColor: ArtworkColor.lightTint(from: dominant))
            let backgroundKey = "\(store.state.source.rawValue):\(store.state.title):\(store.state.artworkURL?.absoluteString ?? "")"

        return ZStack {
                background(dominant: dominant, width: width)
                    .id(backgroundKey)
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.8), value: backgroundKey)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                HStack(spacing: gap) {
                    artwork(side: artSide)
                    playerColumn(height: height, width: columnWidth, mutedTint: mutedTint, lightTint: lightTint)
                        .frame(width: columnWidth, height: artSide)
                }
                .frame(width: groupWidth, height: artSide)
                .position(x: width / 2, y: height / 2)

                if !store.isSpotifyLoggedIn {
                    VStack(alignment: .leading) {
                        Button(action: openLogin) {
                            Text("Log in with Spotify")
                                .font(.system(size: max(11, height * 0.035), weight: .semibold))
                                .foregroundStyle(.white.opacity(0.75))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(.black.opacity(0.18), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.leading, width * 0.035)
                    .padding(.top, height * 0.025)
                }

                if let toast = store.toastMessage {
                    Text(toast)
                        .font(.system(size: max(12, height * 0.035), weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.black.opacity(0.65), in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, height * 0.035)
                        .allowsHitTesting(false)
                }

                HStack(spacing: 10) {
                    VolumeControlView(store: store, width: width, height: height, lightTint: lightTint, mutedTint: mutedTint)
                    OutputDeviceButton(store: store, height: height, mutedTint: mutedTint)
                }
                .frame(width: columnWidth, height: max(48, height * 0.075), alignment: .trailing)
                .position(x: columnX + columnWidth / 2, y: columnY + max(24, height * 0.0375))
                .zIndex(100)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(
                TapGesture()
                    .onEnded { store.recordTouch() }
            )
            .sheet(isPresented: $isDebugPresented) {
                DebugSheet(
                    store: store,
                    currentPage: (StandByPage(rawValue: savedPage) ?? .music).rawValue.capitalized,
                    pageWidth: width,
                    screenWidth: UIScreen.main.bounds.width,
                    horizontalOffset: musicPageHorizontalOffset
                )
            }
    }

    private func background(dominant: UIColor, width: CGFloat) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(uiColor: ArtworkColor.brightness(dominant, multipliedBy: 0.45)),
                    Color(uiColor: ArtworkColor.brightness(dominant, multipliedBy: 0.22))
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color.white.opacity(0.075), .clear],
                center: UnitPoint(x: 0.27, y: 0.42),
                startRadius: 4,
                endRadius: width * 0.68
            )
        }
    }

    private func artwork(side: CGFloat) -> some View {
        Group {
            if let image = store.state.artworkImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [.purple, .orange], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "music.note")
                        .font(.system(size: side * 0.35, weight: .medium))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: side * 0.07, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 24, x: 0, y: 10)
        .scaleEffect(isArtworkBouncing ? 0.94 : 1)
        .onTapGesture(perform: bounceArtwork)
        .onLongPressGesture(minimumDuration: 1) { isDebugPresented = true }
        .accessibilityLabel("Album artwork. Long press for debug information.")
    }

    private func bounceArtwork() {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.46)) {
            isArtworkBouncing = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.42)) {
                isArtworkBouncing = false
            }
        }
    }

    private func playerColumn(height: CGFloat, width: CGFloat, mutedTint: Color, lightTint: Color) -> some View {
        TimelineView(.animation(minimumInterval: 0.2)) { timeline in
            let position = store.state.displayedPosition(at: timeline.date)
            VStack(spacing: 0) {
                Color.clear.frame(height: max(48, height * 0.075))
                Spacer(minLength: height * 0.01)
                MarqueeText(text: store.state.title, font: .system(size: height * 0.085, weight: .heavy), color: .white.opacity(0.95))
                    .frame(height: height * 0.105)
                MarqueeText(text: store.state.artist, font: .system(size: height * 0.055, weight: .bold), color: mutedTint)
                    .frame(height: height * 0.07)
                Spacer(minLength: height * 0.015)
                TimelineView(.periodic(from: .now, by: 1)) { idleTimeline in
                    controlsRow(height: height)
                        .opacity(idleTimeline.date.timeIntervalSince(store.lastTouchTime) > 20 ? 0.55 : 1)
                }
                .padding(.bottom, height * 0.045)
                ProgressBarView(positionMs: position, durationMs: store.state.durationMs, height: height * 0.032, fillColor: lightTint) {
                    store.seek(to: $0)
                }
                HStack {
                    Text(Self.timeString(position))
                    Spacer()
                    Text("-\(Self.timeString(max(0, store.state.durationMs - position)))")
                }
                .font(.system(size: height * 0.045, weight: .bold))
                .foregroundStyle(mutedTint)
                .lineLimit(1)
                .minimumScaleFactor(1.0)
                Spacer(minLength: 0)
            }
            .frame(width: width, height: min(height * 0.74, width * 0.36))
        }
    }

    private func controlsRow(height: CGFloat) -> some View {
        let isIdle = store.state.source == .idle
        return HStack {
            transportButton("backward.fill", size: height * 0.105, label: "Previous track", disabled: isIdle) { store.previous() }
            transportButton(store.state.isPlaying ? "pause.fill" : "play.fill", size: height * 0.14, label: store.state.isPlaying ? "Pause" : "Play", disabled: isIdle) {
                store.togglePlayPause()
            }
            .contentTransition(.symbolEffect(.replace))
            transportButton("forward.fill", size: height * 0.105, label: "Next track", disabled: isIdle) { store.next() }
        }
    }

    private func transportButton(_ symbol: String, size: CGFloat, label: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(HapticPressStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
        .accessibilityLabel(label)
    }

    private static func timeString(_ milliseconds: Int) -> String {
        let seconds = max(0, milliseconds) / 1_000
        return "\(seconds / 60):\(String(format: "%02d", seconds % 60))"
    }
}

private struct StandByPageOffsetPreferenceKey: PreferenceKey {
    static var defaultValue: [Int: CGFloat] = [:]

    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, newest in newest })
    }
}

private struct HapticPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.55), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { wasPressed, isPressed in
                if !wasPressed && isPressed {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
    }
}
