import SwiftUI

struct ProgressBarView: View {
    let positionMs: Int
    let durationMs: Int
    let height: CGFloat
    let fillColor: Color
    let onSeek: (Int) -> Void

    @State private var dragPositionMs: Int?
    @State private var isDragging = false

    var body: some View {
        GeometryReader { geometry in
            let visiblePosition = dragPositionMs ?? positionMs
            let fraction = durationMs > 0
                ? min(1, max(0, CGFloat(visiblePosition) / CGFloat(durationMs)))
                : 0
            let fillWidth = geometry.size.width * fraction

            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.white.opacity(0.25))
                Rectangle()
                    .fill(fillColor)
                    .frame(width: fillWidth)
                    .animation(nil, value: fillWidth)
            }
            .frame(height: height)
            .clipShape(Capsule())
            .scaleEffect(x: 1, y: isDragging ? 1.5 : 1, anchor: .center)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDragging)
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        isDragging = true
                        dragPositionMs = position(at: value.location.x, width: geometry.size.width)
                    }
                    .onEnded { value in
                        let finalPosition = position(at: value.location.x, width: geometry.size.width)
                        dragPositionMs = nil
                        isDragging = false
                        onSeek(finalPosition)
                    }
            )
        }
        .frame(height: height)
        .onChange(of: durationMs) { _, _ in
            dragPositionMs = nil
        }
    }

    private func position(at x: CGFloat, width: CGFloat) -> Int {
        guard durationMs > 0, width > 0 else {
            return 0
        }
        let fraction = min(1, max(0, x / width))
        return Int(CGFloat(durationMs) * fraction)
    }
}
