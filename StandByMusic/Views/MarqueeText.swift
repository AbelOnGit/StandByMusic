import SwiftUI

private struct MeasuredTextWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct MarqueeText: View {
    let text: String
    let font: Font
    let color: Color

    @State private var textWidth: CGFloat = 0
    @State private var animationStart = Date()

    var body: some View {
        GeometryReader { geometry in
            let availableWidth = geometry.size.width
            TimelineView(
                .animation(
                    minimumInterval: 1.0 / 30.0,
                    paused: textWidth <= availableWidth
                )
            ) { timeline in
                let overflows = textWidth > availableWidth
                let elapsed = max(0, timeline.date.timeIntervalSince(animationStart))
                let distance = overflows ? scrollDistance(after: elapsed) : 0

                if overflows {
                    HStack(spacing: 60) {
                        marqueeLabel
                        marqueeLabel
                    }
                    .offset(x: -distance)
                    .frame(width: availableWidth, height: geometry.size.height, alignment: .leading)
                    .mask {
                        overflowMask(showLeadingFade: distance > 0)
                    }
                    .clipped()
                } else {
                    Text(text)
                        .font(font)
                        .foregroundStyle(color)
                        .lineLimit(1)
                        .minimumScaleFactor(1.0)
                        .frame(width: availableWidth, height: geometry.size.height, alignment: .leading)
                }
            }
            .overlay(alignment: .topLeading) {
                Text(text)
                    .font(font)
                    .lineLimit(1)
                    .minimumScaleFactor(1.0)
                    .fixedSize(horizontal: true, vertical: false)
                    .background {
                        GeometryReader { measuredGeometry in
                            Color.clear.preference(
                                key: MeasuredTextWidthKey.self,
                                value: measuredGeometry.size.width
                            )
                        }
                    }
                    .hidden()
            }
            .onPreferenceChange(MeasuredTextWidthKey.self) { width in
                if abs(width - textWidth) > 0.5 {
                    textWidth = width
                }
            }
        }
        .onChange(of: text) { _, _ in
            animationStart = Date()
            textWidth = 0
        }
        .accessibilityLabel(text)
    }

    private var marqueeLabel: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(1.0)
            .fixedSize(horizontal: true, vertical: false)
    }

    private func overflowMask(showLeadingFade: Bool) -> LinearGradient {
        LinearGradient(
            stops: [
                .init(color: showLeadingFade ? .clear : .white, location: 0),
                .init(color: .white, location: showLeadingFade ? 0.06 : 0.06),
                .init(color: .white, location: 0.94),
                .init(color: .clear, location: 1)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    private func scrollDistance(after elapsed: TimeInterval) -> CGFloat {
        let travelDistance = Double(textWidth + 60)
        let travelDuration = travelDistance / 40
        let cycleDuration = travelDuration + 2
        guard cycleDuration > 0 else {
            return 0
        }
        let cycleTime = elapsed.truncatingRemainder(dividingBy: cycleDuration)
        guard cycleTime > 2 else {
            return 0
        }
        return CGFloat(min(travelDistance, (cycleTime - 2) * 40))
    }
}
