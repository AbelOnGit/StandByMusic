import SwiftUI
import UIKit

struct ClockPageView: View {
    @ObservedObject var store: NowPlayingStore
    @ObservedObject var preferences: ClockPreferencesStore
    @Binding var isEditing: Bool

    @State private var style: StandByClockStyle = .digital
    @State private var styleBeforeEditing: StandByClockStyle = .digital
    @State private var savedStylesBeforeEditing: [StandByClockStyle: ClockStyleSettings] = [:]
    @State private var isCustomizePresented = false
    @AppStorage("standByClockStyle") private var savedStyleRawValue = StandByClockStyle.digital.rawValue

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { appearanceTimeline in
            GeometryReader { geometry in
                let width = geometry.size.width
                let height = geometry.size.height
                let settings = preferences.settings(for: style)
                let dominant = store.state.dominantColor ?? ArtworkColor.dominantColor(from: store.state.artworkImage)
                let nightMode = isNightModeActive(at: appearanceTimeline.date)
                let previewWidth = isCustomizePresented ? width * 0.53 : width
                let previewSize = min(height * (isCustomizePresented ? 0.42 : isEditing ? 0.30 : 0.54), previewWidth * 0.44)

                ZStack {
                    clockBackground(settings: settings, dominant: dominant)
                        .ignoresSafeArea()

                    HStack(spacing: 0) {
                        TimelineView(.periodic(from: .now, by: 1)) { timeline in
                            ClockFaceView(
                                style: style,
                                settings: settings,
                                date: timeline.date,
                                size: previewSize,
                                color: settings.clockColor.color
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                            .onLongPressGesture(minimumDuration: 0.8) {
                                beginEditing()
                            }
                            .onTapGesture {
                                if isEditing {
                                    openCustomizeOptions()
                                }
                            }
                            .simultaneousGesture(
                                DragGesture(minimumDistance: 28)
                                    .onEnded { value in
                                        guard isEditing else {
                                            return
                                        }
                                        moveStyle(by: value.translation.width < 0 ? 1 : -1)
                                    }
                            )
                        }
                        .frame(width: previewWidth, height: height)

                        if isCustomizePresented {
                            ClockCustomizeView(
                                style: style,
                                preferences: preferences,
                                onClose: closeCustomizeOptions,
                                onSelectStyle: selectStyle
                            )
                            .frame(width: width - previewWidth, height: height * 0.78)
                            .padding(.vertical, height * 0.11)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                        }
                    }
                    .frame(width: width, height: height)

                    if nightMode {
                        Color.red.opacity(0.22)
                            .blendMode(.screen)
                            .allowsHitTesting(false)
                        Color.black.opacity(0.36)
                            .allowsHitTesting(false)
                    }

                    if isEditing {
                        editorChrome(width: width, height: height, showsStyleControls: !isCustomizePresented)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    } else {
                        VStack {
                            HStack {
                                Label("CLOCK", systemImage: "clock")
                                    .font(.system(size: max(11, height * 0.028), weight: .bold, design: .rounded))
                                    .tracking(2)
                                    .foregroundStyle(.white.opacity(0.55))
                                Spacer()
                                Text(style.title.uppercased())
                                    .font(.system(size: max(10, height * 0.025), weight: .semibold))
                                    .tracking(2)
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                            Spacer()
                            Text("Touch and hold the clock to customize")
                                .font(.system(size: max(10, height * 0.025), weight: .medium))
                                .foregroundStyle(.white.opacity(0.4))
                        }
                        .padding(.horizontal, width * 0.055)
                        .padding(.vertical, height * 0.045)
                        .allowsHitTesting(false)
                    }
                }
                .animation(.easeInOut(duration: 0.35), value: style)
                .animation(.easeInOut(duration: 0.45), value: nightMode)
                .animation(.spring(response: 0.48, dampingFraction: 0.88), value: isCustomizePresented)
            }
        }
        .onChange(of: isEditing) { _, editing in
            if editing {
                savedStylesBeforeEditing = preferences.styles
                styleBeforeEditing = style
            } else {
                isCustomizePresented = false
            }
        }
        .onDisappear {
            isEditing = false
            isCustomizePresented = false
        }
        .onAppear {
            if let savedStyle = StandByClockStyle(rawValue: savedStyleRawValue) {
                style = savedStyle
            } else {
                style = .digital
                savedStyleRawValue = StandByClockStyle.digital.rawValue
            }
        }
        .onChange(of: style) { _, newStyle in
            savedStyleRawValue = newStyle.rawValue
        }
    }

    private func isNightModeActive(at date: Date) -> Bool {
        guard preferences.nightModeEnabled else {
            return false
        }
        let hour = Calendar.autoupdatingCurrent.component(.hour, from: date)
        if preferences.nightStartHour >= 7 {
            return hour >= preferences.nightStartHour || hour < 7
        }
        return hour >= preferences.nightStartHour && hour < 7
    }

    private func clockBackground(settings: ClockStyleSettings, dominant: UIColor) -> some View {
        Group {
            switch settings.backgroundStyle {
            case .black:
                Color.black
            case .solid:
                settings.backgroundColor.color
            case .artwork:
                LinearGradient(
                    colors: [Color(uiColor: ArtworkColor.brightness(dominant, multipliedBy: 0.45)),
                             Color(uiColor: ArtworkColor.brightness(dominant, multipliedBy: 0.20))],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .gradient:
                LinearGradient(
                    colors: [settings.backgroundColor.color, settings.clockColor.color.opacity(0.7)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .overlay {
            RadialGradient(
                colors: [.white.opacity(0.08), .clear],
                center: .center,
                startRadius: 0,
                endRadius: 620
            )
        }
    }

    private func beginEditing() {
        styleBeforeEditing = style
        savedStylesBeforeEditing = preferences.styles
        withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
            isEditing = true
        }
    }

    private func editorChrome(width: CGFloat, height: CGFloat, showsStyleControls: Bool) -> some View {
        VStack(spacing: 0) {
            editorHeader(width: width, height: height)

            if showsStyleControls {
                Spacer()

                HStack(spacing: 16) {
                    Button {
                        moveStyle(by: -1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .bold))
                            .frame(width: 42, height: 42)
                            .background(.white.opacity(0.12), in: Circle())
                    }
                    .accessibilityLabel("Previous clock style")

                    HStack(spacing: 9) {
                        ForEach(StandByClockStyle.allCases) { item in
                            Button {
                                selectStyle(item)
                            } label: {
                                VStack(spacing: 7) {
                                    Image(systemName: item.symbol)
                                        .font(.system(size: 17, weight: .medium))
                                    Text(item.title)
                                        .font(.system(size: 11, weight: .semibold))
                                }
                                .foregroundStyle(style == item ? Color.white : Color.white.opacity(0.62))
                                .frame(width: max(74, width * 0.083), height: 62)
                                .background(style == item ? .white.opacity(0.19) : .white.opacity(0.065), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                                        .strokeBorder(.white.opacity(style == item ? 0.28 : 0.08), lineWidth: 1)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 28)
                            .onEnded { value in
                                if value.translation.width < -24 {
                                    moveStyle(by: 1)
                                } else if value.translation.width > 24 {
                                    moveStyle(by: -1)
                                }
                            }
                    )

                    Button {
                        moveStyle(by: 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 15, weight: .bold))
                            .frame(width: 42, height: 42)
                            .background(.white.opacity(0.12), in: Circle())
                    }
                    .accessibilityLabel("Next clock style")
                }
                .foregroundStyle(.white)

                HStack(spacing: 12) {
                    Button(action: openCustomizeOptions) {
                        Label("Customize", systemImage: "slider.horizontal.3")
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 21)
                            .padding(.vertical, 12)
                            .background(.white, in: Capsule())
                            .foregroundStyle(.black.opacity(0.84))
                    }
                    .buttonStyle(.plain)

                    Text("Swipe to explore styles")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .padding(.top, 15)
                .padding(.bottom, height * 0.045)
            } else {
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(.white)
        .background {
            LinearGradient(
                colors: [.black.opacity(0.35), .clear, .black.opacity(0.68)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }

    private func editorHeader(width: CGFloat, height: CGFloat) -> some View {
        HStack {
            Button("Cancel") {
                preferences.replaceAll(with: savedStylesBeforeEditing)
                style = styleBeforeEditing
                closeEditing()
            }
            .foregroundStyle(.white.opacity(0.8))

            Spacer()

            Text("CUSTOMIZE CLOCK")
                .font(.system(size: max(11, height * 0.03), weight: .bold))
                .tracking(2.4)
                .foregroundStyle(.white.opacity(0.68))

            Spacer()

            Button("Done", action: closeEditing)
                .fontWeight(.bold)
                .foregroundStyle(.white)
        }
        .padding(.horizontal, width * 0.055)
        .padding(.top, height * 0.045)
    }

    private func openCustomizeOptions() {
        withAnimation(.spring(response: 0.48, dampingFraction: 0.88)) {
            isCustomizePresented = true
        }
    }

    private func closeCustomizeOptions() {
        withAnimation(.spring(response: 0.48, dampingFraction: 0.88)) {
            isCustomizePresented = false
        }
    }

    private func selectStyle(_ newStyle: StandByClockStyle) {
        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
            style = newStyle
        }
    }

    private func closeEditing() {
        withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
            isEditing = false
            isCustomizePresented = false
        }
    }

    private func moveStyle(by delta: Int) {
        let styles = StandByClockStyle.allCases
        guard let currentIndex = styles.firstIndex(of: style) else {
            return
        }
        let nextIndex = (currentIndex + delta + styles.count) % styles.count
        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
            style = styles[nextIndex]
        }
    }
}

private struct ClockFaceView: View {
    let style: StandByClockStyle
    let settings: ClockStyleSettings
    let date: Date
    let size: CGFloat
    let color: Color

    var body: some View {
        VStack(spacing: size * 0.075) {
            if settings.showsDate {
                Text(formattedDate(date))
                    .font(.system(size: size * 0.072, weight: .semibold, design: settings.fontStyle.design))
                    .tracking(2.1)
                    .foregroundStyle(color.opacity(0.72))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .transition(.opacity)
            }

            Group {
                switch style {
                case .digital:
                    digitalFace
                case .analog:
                    analogFace
                case .world:
                    worldFace
                case .float:
                    floatFace
                }
            }
            .foregroundStyle(color)
        }
        .animation(.easeInOut(duration: 0.28), value: settings.showsDate)
        .padding(.horizontal, size * 0.08)
    }

    private var digitalFace: some View {
        Text(formattedTime(date, settings: settings))
            .font(clockFont(size: size * 0.47))
            .fontWidth(fontWidth)
            .tracking(CGFloat(settings.width) * 3.5)
            .monospacedDigit()
            .shadow(color: color.opacity(0.18), radius: 26, y: 8)
            .scaleEffect(CGFloat(settings.size))
            .lineLimit(1)
            .minimumScaleFactor(0.78)
    }

    private var analogFace: some View {
        Canvas { context, canvasSize in
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let radius = min(canvasSize.width, canvasSize.height) * 0.465
            let calendar = Calendar.autoupdatingCurrent
            let hour = Double(calendar.component(.hour, from: date) % 12)
            let minute = Double(calendar.component(.minute, from: date))
            let second = Double(calendar.component(.second, from: date))

            var outline = Path()
            outline.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            context.stroke(outline, with: .color(color.opacity(0.28)), lineWidth: max(1, size * 0.004))

            for tick in 0..<60 {
                let angle = Double(tick) * .pi / 30
                let major = tick.isMultiple(of: 5)
                let innerRadius = radius * (major ? 0.82 : 0.89)
                let outerRadius = radius * 0.94
                let start = CGPoint(x: center.x + CGFloat(sin(angle)) * innerRadius, y: center.y - CGFloat(cos(angle)) * innerRadius)
                let end = CGPoint(x: center.x + CGFloat(sin(angle)) * outerRadius, y: center.y - CGFloat(cos(angle)) * outerRadius)
                var mark = Path()
                mark.move(to: start)
                mark.addLine(to: end)
                context.stroke(mark, with: .color(color.opacity(major ? 0.8 : 0.3)), lineWidth: major ? size * 0.008 : size * 0.003)
            }

            drawHand(&context, center: center, angle: (hour + minute / 60) * .pi / 6, length: radius * 0.49, width: size * 0.025, color: color)
            drawHand(&context, center: center, angle: minute * .pi / 30, length: radius * 0.72, width: size * 0.016, color: color)
            if settings.showsSeconds {
                drawHand(&context, center: center, angle: second * .pi / 30, length: radius * 0.79, width: size * 0.005, color: color.opacity(0.72))
            }

            let dot = CGRect(x: center.x - size * 0.025, y: center.y - size * 0.025, width: size * 0.05, height: size * 0.05)
            context.fill(Path(ellipseIn: dot), with: .color(color))
        }
        .frame(width: size * 0.88, height: size * 0.88)
        .scaleEffect(CGFloat(settings.size))
        .accessibilityLabel("Analog clock showing \(formattedTime(date, settings: settings))")
    }

    private var worldFace: some View {
        let localLocation = WorldClockLocation.current
        return VStack(spacing: size * 0.02) {
            WorldMapArtwork(location: localLocation)
                .frame(width: size * 1.40, height: size * 0.48)

            Text(formattedTime(date, settings: settings))
                .font(clockFont(size: size * 0.25))
                .fontWidth(fontWidth)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text("LOCAL TIME · \(localLocation.city.uppercased())")
                .font(.system(size: size * 0.038, weight: .semibold, design: .rounded))
                .tracking(1.8)
                .foregroundStyle(color.opacity(0.76))
                .lineLimit(1)
        }
        .scaleEffect(CGFloat(settings.size))
    }

    private var floatFace: some View {
        HStack(spacing: size * 0.018) {
            ForEach(Array(formattedTime(date, settings: settings).enumerated()), id: \.offset) { item in
                let character = item.element
                Text(String(character))
                    .font(clockFont(size: size * 0.48))
                    .fontWidth(fontWidth)
                    .monospacedDigit()
                    .foregroundStyle(color.opacity(character == ":" ? 0.58 : 1))
                    .padding(.horizontal, size * (character == ":" ? 0.005 : 0.028))
                    .padding(.vertical, size * 0.018)
                    .background {
                        if character != ":" {
                            RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
                                .fill(color.opacity(0.095))
                                .overlay {
                                    RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
                                        .strokeBorder(color.opacity(0.17), lineWidth: 1)
                                }
                        }
                    }
                    .shadow(color: color.opacity(0.16), radius: 18, y: 8)
            }
        }
        .scaleEffect(CGFloat(settings.size))
        .lineLimit(1)
        .minimumScaleFactor(0.68)
    }

    private var fontWidth: Font.Width {
        if settings.width < -0.35 { return .compressed }
        if settings.width > 0.35 { return .expanded }
        return .standard
    }

    private func clockFont(size: CGFloat) -> Font {
        .system(size: size, weight: settings.fontWeight, design: settings.fontStyle.design)
    }

    private func formattedTime(_ date: Date, settings: ClockStyleSettings) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = .autoupdatingCurrent
        if settings.uses24HourTime {
            formatter.dateFormat = settings.showsSeconds ? "HH:mm:ss" : "HH:mm"
        } else {
            formatter.dateFormat = settings.showsSeconds ? "h:mm:ss a" : "h:mm a"
        }
        return formatter.string(from: date)
    }

    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "EEEE  ·  MMMM d"
        return formatter.string(from: date).uppercased()
    }

    private func drawHand(_ context: inout GraphicsContext, center: CGPoint, angle: Double, length: CGFloat, width: CGFloat, color: Color) {
        var path = Path()
        path.move(to: center)
        path.addLine(to: CGPoint(x: center.x + CGFloat(sin(angle)) * length, y: center.y - CGFloat(cos(angle)) * length))
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}

private struct WorldClockLocation {
    let city: String
    let point: CGPoint

    static var current: WorldClockLocation {
        let zone = TimeZone.autoupdatingCurrent.identifier
        let locations: [String: WorldClockLocation] = [
            "America/Los_Angeles": .init(city: "Los Angeles", point: CGPoint(x: 0.17, y: 0.38)),
            "America/Denver": .init(city: "Denver", point: CGPoint(x: 0.22, y: 0.36)),
            "America/Phoenix": .init(city: "Phoenix", point: CGPoint(x: 0.22, y: 0.42)),
            "America/Chicago": .init(city: "Chicago", point: CGPoint(x: 0.27, y: 0.35)),
            "America/New_York": .init(city: "New York", point: CGPoint(x: 0.32, y: 0.34)),
            "America/Toronto": .init(city: "Toronto", point: CGPoint(x: 0.31, y: 0.31)),
            "America/Anchorage": .init(city: "Anchorage", point: CGPoint(x: 0.13, y: 0.26)),
            "Pacific/Honolulu": .init(city: "Honolulu", point: CGPoint(x: 0.20, y: 0.58)),
            "Europe/London": .init(city: "London", point: CGPoint(x: 0.49, y: 0.29)),
            "Europe/Paris": .init(city: "Paris", point: CGPoint(x: 0.51, y: 0.32)),
            "Europe/Berlin": .init(city: "Berlin", point: CGPoint(x: 0.53, y: 0.30)),
            "Asia/Tokyo": .init(city: "Tokyo", point: CGPoint(x: 0.85, y: 0.39)),
            "Asia/Seoul": .init(city: "Seoul", point: CGPoint(x: 0.82, y: 0.37)),
            "Asia/Shanghai": .init(city: "Shanghai", point: CGPoint(x: 0.76, y: 0.43)),
            "Asia/Kolkata": .init(city: "Kolkata", point: CGPoint(x: 0.68, y: 0.48)),
            "Australia/Sydney": .init(city: "Sydney", point: CGPoint(x: 0.86, y: 0.78)),
            "Australia/Perth": .init(city: "Perth", point: CGPoint(x: 0.77, y: 0.76))
        ]
        if let location = locations[zone] {
            return location
        }
        if zone.hasPrefix("America/") { return .init(city: "Americas", point: CGPoint(x: 0.28, y: 0.38)) }
        if zone.hasPrefix("Europe/") || zone.hasPrefix("Africa/") { return .init(city: "Europe / Africa", point: CGPoint(x: 0.52, y: 0.38)) }
        if zone.hasPrefix("Asia/") { return .init(city: "Asia", point: CGPoint(x: 0.72, y: 0.40)) }
        if zone.hasPrefix("Australia/") { return .init(city: "Australia", point: CGPoint(x: 0.84, y: 0.78)) }
        return .init(city: "Local region", point: CGPoint(x: 0.50, y: 0.42))
    }
}

private struct WorldMapArtwork: View {
    let location: WorldClockLocation

    private let landmasses: [[CGPoint]] = [
        [CGPoint(x: 0.03, y: 0.22), CGPoint(x: 0.10, y: 0.12), CGPoint(x: 0.20, y: 0.14), CGPoint(x: 0.29, y: 0.22), CGPoint(x: 0.32, y: 0.33), CGPoint(x: 0.26, y: 0.43), CGPoint(x: 0.21, y: 0.45), CGPoint(x: 0.18, y: 0.58), CGPoint(x: 0.12, y: 0.53), CGPoint(x: 0.08, y: 0.39), CGPoint(x: 0.04, y: 0.34)],
        [CGPoint(x: 0.22, y: 0.50), CGPoint(x: 0.29, y: 0.53), CGPoint(x: 0.34, y: 0.65), CGPoint(x: 0.32, y: 0.78), CGPoint(x: 0.28, y: 0.95), CGPoint(x: 0.24, y: 0.80), CGPoint(x: 0.22, y: 0.65)],
        [CGPoint(x: 0.27, y: 0.10), CGPoint(x: 0.33, y: 0.09), CGPoint(x: 0.35, y: 0.16), CGPoint(x: 0.31, y: 0.20), CGPoint(x: 0.27, y: 0.17)],
        [CGPoint(x: 0.43, y: 0.23), CGPoint(x: 0.48, y: 0.18), CGPoint(x: 0.55, y: 0.20), CGPoint(x: 0.59, y: 0.25), CGPoint(x: 0.57, y: 0.31), CGPoint(x: 0.53, y: 0.33), CGPoint(x: 0.51, y: 0.39), CGPoint(x: 0.47, y: 0.37), CGPoint(x: 0.44, y: 0.32)],
        [CGPoint(x: 0.47, y: 0.37), CGPoint(x: 0.54, y: 0.38), CGPoint(x: 0.60, y: 0.47), CGPoint(x: 0.59, y: 0.60), CGPoint(x: 0.55, y: 0.75), CGPoint(x: 0.51, y: 0.69), CGPoint(x: 0.49, y: 0.54), CGPoint(x: 0.46, y: 0.44)],
        [CGPoint(x: 0.56, y: 0.20), CGPoint(x: 0.67, y: 0.13), CGPoint(x: 0.80, y: 0.16), CGPoint(x: 0.91, y: 0.22), CGPoint(x: 0.98, y: 0.31), CGPoint(x: 0.93, y: 0.38), CGPoint(x: 0.85, y: 0.39), CGPoint(x: 0.82, y: 0.47), CGPoint(x: 0.76, y: 0.47), CGPoint(x: 0.71, y: 0.42), CGPoint(x: 0.65, y: 0.45), CGPoint(x: 0.61, y: 0.37), CGPoint(x: 0.57, y: 0.34)],
        [CGPoint(x: 0.78, y: 0.55), CGPoint(x: 0.86, y: 0.54), CGPoint(x: 0.92, y: 0.62), CGPoint(x: 0.90, y: 0.72), CGPoint(x: 0.85, y: 0.80), CGPoint(x: 0.80, y: 0.75), CGPoint(x: 0.77, y: 0.66)],
        [CGPoint(x: 0.38, y: 0.13), CGPoint(x: 0.42, y: 0.11), CGPoint(x: 0.44, y: 0.15), CGPoint(x: 0.41, y: 0.18)]
    ]

    var body: some View {
        Canvas { context, canvasSize in
            let columns = 58
            let rows = 20
            let dotRadius = max(0.9, canvasSize.width * 0.0032)
            for row in 0..<rows {
                for column in 0..<columns {
                    let point = CGPoint(x: (CGFloat(column) + 0.5) / CGFloat(columns), y: (CGFloat(row) + 0.5) / CGFloat(rows))
                    guard landmasses.contains(where: { contains(point, polygon: $0) }) else { continue }
                    let rect = CGRect(x: point.x * canvasSize.width - dotRadius, y: point.y * canvasSize.height - dotRadius, width: dotRadius * 2, height: dotRadius * 2)
                    context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.74)))
                }
            }

            let cityMarkers = [CGPoint(x: 0.29, y: 0.35), CGPoint(x: 0.49, y: 0.30), CGPoint(x: 0.54, y: 0.31), CGPoint(x: 0.76, y: 0.43), CGPoint(x: 0.85, y: 0.39)]
            for marker in cityMarkers {
                drawMarker(in: &context, point: marker, size: canvasSize, radius: dotRadius * 1.8, color: .orange.opacity(0.94))
            }
            drawMarker(in: &context, point: location.point, size: canvasSize, radius: dotRadius * 2.7, color: .yellow)
        }
        .accessibilityLabel("Dotted world map with a marker for the local time zone")
    }

    private func contains(_ point: CGPoint, polygon: [CGPoint]) -> Bool {
        guard polygon.count > 2 else { return false }
        var isInside = false
        var previous = polygon.count - 1
        for current in polygon.indices {
            let a = polygon[current]
            let b = polygon[previous]
            let crosses = (a.y > point.y) != (b.y > point.y)
            if crosses && point.x < (b.x - a.x) * (point.y - a.y) / (b.y - a.y) + a.x {
                isInside.toggle()
            }
            previous = current
        }
        return isInside
    }

    private func drawMarker(in context: inout GraphicsContext, point: CGPoint, size: CGSize, radius: CGFloat, color: Color) {
        let center = CGPoint(x: point.x * size.width, y: point.y * size.height)
        let halo = CGRect(x: center.x - radius * 2.2, y: center.y - radius * 2.2, width: radius * 4.4, height: radius * 4.4)
        let dot = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: halo), with: .color(color.opacity(0.22)))
        context.fill(Path(ellipseIn: dot), with: .color(color))
    }
}

private struct ClockCustomizeView: View {
    let style: StandByClockStyle
    @ObservedObject var preferences: ClockPreferencesStore
    let onClose: () -> Void
    let onSelectStyle: (StandByClockStyle) -> Void

    private let swatches: [ClockRGB] = [
        ClockRGB(red: 0.94, green: 0.91, blue: 0.84),
        ClockRGB(red: 0.97, green: 0.72, blue: 0.38),
        ClockRGB(red: 0.97, green: 0.39, blue: 0.37),
        ClockRGB(red: 0.94, green: 0.47, blue: 0.68),
        ClockRGB(red: 0.73, green: 0.57, blue: 0.96),
        ClockRGB(red: 0.38, green: 0.68, blue: 0.98),
        ClockRGB(red: 0.36, green: 0.83, blue: 0.77),
        ClockRGB(red: 0.66, green: 0.84, blue: 0.47)
    ]

    var body: some View {
        let settings = preferences.settings(for: style)
        VStack(spacing: 0) {
            HStack {
                Text("CLOCK OPTIONS")
                    .font(.system(size: 13, weight: .bold))
                    .tracking(1.5)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 30, height: 30)
                        .background(.white.opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close clock options")
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 13) {
                    sectionTitle("Style")
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 7) {
                        ForEach(StandByClockStyle.allCases) { clockStyle in
                            Button {
                                onSelectStyle(clockStyle)
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: clockStyle.symbol)
                                    Text(clockStyle.title)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    Spacer(minLength: 0)
                                }
                                .font(.system(size: 12, weight: .semibold))
                                .padding(.horizontal, 10)
                                .frame(maxWidth: .infinity, minHeight: 34)
                                .background(style == clockStyle ? .white.opacity(0.2) : .white.opacity(0.07), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    sectionTitle("Clock face")
                    HStack(spacing: 6) {
                        ForEach(ClockFontStyle.allCases) { font in
                            Button {
                                update { $0.fontStyle = font }
                            } label: {
                                Text(font.title)
                                    .font(.system(size: 12, weight: settings.fontStyle == font ? .semibold : .medium, design: font.design))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(settings.fontStyle == font ? Color.white.opacity(0.16) : Color.white.opacity(0.06), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    labeledSlider("Weight", value: Binding(get: { settings.weight }, set: { newValue in update { $0.weight = newValue } }), range: 0...1)
                    labeledSlider("Width", value: Binding(get: { settings.width }, set: { newValue in update { $0.width = newValue } }), range: -1...1)
                    labeledSlider("Size", value: Binding(get: { settings.size }, set: { newValue in update { $0.size = newValue } }), range: 0.7...1.3)

                    HStack(spacing: 10) {
                        Toggle("24-hour", isOn: Binding(get: { settings.uses24HourTime }, set: { newValue in update { $0.uses24HourTime = newValue } }))
                        Toggle("Seconds", isOn: Binding(get: { settings.showsSeconds }, set: { newValue in update { $0.showsSeconds = newValue } }))
                        Toggle("Date", isOn: Binding(get: { settings.showsDate }, set: { newValue in update { $0.showsDate = newValue } }))
                    }
                    .font(.system(size: 11, weight: .medium))
                    .tint(Color(red: 0.46, green: 0.48, blue: 0.98))

                    sectionTitle("Color")
                    HStack(spacing: 7) {
                        ForEach(Array(swatches.enumerated()), id: \.offset) { item in
                            let swatch = item.element
                            Button {
                                update { $0.clockColor = swatch }
                            } label: {
                                Circle()
                                    .fill(swatch.color)
                                    .frame(width: 20, height: 20)
                                    .overlay {
                                        Circle().strokeBorder(.white.opacity(settings.clockColor == swatch ? 0.95 : 0), lineWidth: 2).padding(-3)
                                    }
                            }
                            .buttonStyle(.plain)
                        }
                        ColorPicker("Custom", selection: Binding(
                            get: { settings.clockColor.color },
                            set: { color in update { $0.clockColor = ClockRGB(color: color) } }
                        ), supportsOpacity: false)
                        .labelsHidden()
                        .frame(width: 28)
                    }

                    sectionTitle("Background")
                    Picker("Background", selection: Binding(
                        get: { settings.backgroundStyle },
                        set: { selection in update { $0.backgroundStyle = selection } }
                    )) {
                        ForEach(ClockBackgroundStyle.allCases) { background in
                            Text(background.title).tag(background)
                        }
                    }
                    .pickerStyle(.segmented)

                    if settings.backgroundStyle == .solid || settings.backgroundStyle == .gradient {
                        ColorPicker("Background color", selection: Binding(
                            get: { settings.backgroundColor.color },
                            set: { color in update { $0.backgroundColor = ClockRGB(color: color) } }
                        ), supportsOpacity: false)
                    }

                    sectionTitle("Night mode")
                    Toggle("Dim and tint the clock at night", isOn: $preferences.nightModeEnabled)
                    HStack {
                        Text("Start at")
                        Spacer()
                        Text(String(format: "%02d:00", preferences.nightStartHour))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: Binding(
                        get: { Double(preferences.nightStartHour) },
                        set: { preferences.nightStartHour = Int($0.rounded()) }
                    ), in: 0...23, step: 1)
                    Text("Red night appearance runs from this hour until 7:00 AM.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
            }
        }
        .foregroundStyle(.white)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .preferredColorScheme(.dark)
    }

    private func update(_ change: (inout ClockStyleSettings) -> Void) {
        withAnimation(.easeInOut(duration: 0.22)) {
            preferences.update(style, change)
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold))
            .tracking(1.4)
            .foregroundStyle(.secondary)
    }

    private func labeledSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        VStack(spacing: 2) {
            HStack {
                Text(title)
                Spacer()
            }
            Slider(value: value, in: range)
        }
        .font(.system(size: 13, weight: .medium))
    }
}
