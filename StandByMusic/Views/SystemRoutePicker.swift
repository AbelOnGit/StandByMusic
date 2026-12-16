import AVKit
import SwiftUI

struct SystemRoutePicker: UIViewRepresentable {
    let onPresentRoutes: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPresentRoutes: onPresentRoutes)
    }

    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView(frame: .zero)
        picker.delegate = context.coordinator
        picker.activeTintColor = .clear
        picker.tintColor = .clear
        picker.prioritizesVideoDevices = false
        picker.isUserInteractionEnabled = true
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        context.coordinator.onPresentRoutes = onPresentRoutes
    }

    final class Coordinator: NSObject, AVRoutePickerViewDelegate {
        var onPresentRoutes: () -> Void

        init(onPresentRoutes: @escaping () -> Void) {
            self.onPresentRoutes = onPresentRoutes
        }

        func routePickerViewWillBeginPresentingRoutes(_ routePickerView: AVRoutePickerView) {
            onPresentRoutes()
        }
    }
}

struct OutputDeviceButton: View {
    @EnvironmentObject private var routeObserver: AudioRouteObserver
    @ObservedObject var store: NowPlayingStore

    let height: CGFloat
    let mutedTint: Color

    private var symbol: String {
        switch routeObserver.kind {
        case .phoneSpeaker, .airplay, .other:
            return "airplayaudio"
        case .airpods:
            return "airpods.gen3"
        case .bluetooth, .headphones:
            return "headphones"
        case .car:
            return "car.fill"
        }
    }

    var body: some View {
        ZStack {
            Image(systemName: symbol)
                .font(.system(size: height * 0.065))
                .foregroundStyle(mutedTint)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 48, height: 48)
                .allowsHitTesting(false)

            SystemRoutePicker {
                store.recordOutputButtonTap()
            }
            .frame(width: 48, height: 48)
            .opacity(0.02)
        }
        .frame(width: 48, height: 48)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Audio output: \(routeObserver.currentName)")
    }
}
