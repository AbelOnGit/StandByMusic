import SwiftUI
import UIKit

struct VolumeControlView: View {
    @EnvironmentObject private var volumeController: VolumeController
    @ObservedObject var store: NowPlayingStore

    let width: CGFloat
    let height: CGFloat
    let lightTint: Color
    let mutedTint: Color

    @State private var isExpanded = false
    @State private var isDragging = false
    @State private var isIconPressed = false
    @State private var collapseTask: Task<Void, Never>?
    @State private var lastEndpoint: Int?

    private let iconSlotWidth: CGFloat = 48
    private var iconSlotHeight: CGFloat { max(48, height * 0.075) }
    private var capsuleHeight: CGFloat { height * 0.075 }
    private var sliderWidth: CGFloat { width * 0.30 }

    var body: some View {
        Color.clear
            .frame(width: iconSlotWidth, height: iconSlotHeight)
            .overlay(alignment: .trailing) {
                volumeCapsule
                    .frame(
                        width: isExpanded ? sliderWidth : iconSlotWidth,
                        height: capsuleHeight,
                        alignment: .trailing
                    )
            }
            .onAppear {
                volumeController.attachVolumeViewToActiveWindow()
            }
            .onChange(of: volumeController.hardwareVolumeChangeCount) { oldValue, newValue in
                guard newValue > oldValue else {
                    return
                }
                expandForHardwareChange()
            }
            .onDisappear {
                collapseTask?.cancel()
            }
    }

    private var volumeCapsule: some View {
        GeometryReader { geometry in
            ZStack(alignment: .trailing) {
                Capsule()
                    .fill(Color.white.opacity(0.22))
                    .opacity(isExpanded ? 1 : 0)

                HStack(spacing: 0) {
                    volumeTrack
                    Button(action: toggleExpanded) {
                        volumeIcon
                            .font(.system(size: height * 0.065))
                            .foregroundStyle(mutedTint)
                            .frame(width: iconSlotWidth, height: max(48, capsuleHeight))
                            .scaleEffect(isDragging || isIconPressed ? 1.1 : 1)
                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDragging || isIconPressed)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(VolumeIconPressStyle(isPressed: $isIconPressed))
                    .accessibilityLabel(isExpanded ? "Collapse volume control" : "Expand volume control")
                }
                .frame(width: geometry.size.width, height: geometry.size.height, alignment: .trailing)
            }
            .clipShape(Capsule())
            .scaleEffect(x: 1, y: isDragging || isIconPressed ? 1.25 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isDragging || isIconPressed)
        }
    }

    private var volumeTrack: some View {
        GeometryReader { geometry in
            let trackWidth = max(0, geometry.size.width - 20)
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.white.opacity(0.25))
                Rectangle()
                    .fill(lightTint)
                    .frame(width: trackWidth * CGFloat(volumeController.volume))
                    .animation(nil, value: volumeController.volume)
            }
            .frame(width: trackWidth, height: max(4, capsuleHeight * 0.28))
            .clipShape(Capsule())
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        isDragging = true
                        updateVolume(at: value.location.x - 12, width: trackWidth)
                        scheduleCollapse(after: 3)
                    }
                    .onEnded { value in
                        updateVolume(at: value.location.x - 12, width: trackWidth)
                        isDragging = false
                        lastEndpoint = nil
                        scheduleCollapse(after: 3)
                    }
            )
            .opacity(isExpanded ? 1 : 0)
            .blur(radius: isExpanded ? 0 : 8)
            .animation(
                .easeOut(duration: 0.22).delay(isExpanded ? 0.10 : 0),
                value: isExpanded
            )
            .allowsHitTesting(isExpanded)
        }
    }

    private var volumeIcon: Image {
        volumeController.volume <= 0.001
            ? Image(systemName: "speaker.slash.fill")
            : Image(systemName: "speaker.wave.3.fill", variableValue: Double(volumeController.volume))
    }

    private func toggleExpanded() {
        store.recordVolumeButtonTap()
        let shouldExpand = !isExpanded
        if shouldExpand {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
        withAnimation(.smooth(duration: 0.42)) {
            isExpanded = shouldExpand
        }
        if shouldExpand {
            scheduleCollapse(after: 3)
        } else {
            collapseTask?.cancel()
        }
    }

    private func expandForHardwareChange() {
        withAnimation(.smooth(duration: 0.42)) {
            isExpanded = true
        }
        scheduleCollapse(after: 2)
    }

    private func updateVolume(at x: CGFloat, width: CGFloat) {
        guard width > 0 else {
            return
        }
        let value = Float(min(1, max(0, x / width)))
        volumeController.setVolume(value)
        let endpoint: Int? = value <= 0.001 ? 0 : (value >= 0.999 ? 1 : nil)
        if let endpoint, endpoint != lastEndpoint {
            UISelectionFeedbackGenerator().selectionChanged()
        }
        lastEndpoint = endpoint
        store.recordTouch()
    }

    private func scheduleCollapse(after seconds: Double) {
        collapseTask?.cancel()
        collapseTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            } catch {
                return
            }
            withAnimation(.smooth(duration: 0.42)) {
                isExpanded = false
            }
        }
    }
}

private struct VolumeIconPressStyle: ButtonStyle {
    @Binding var isPressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, pressed in
                isPressed = pressed
            }
    }
}
