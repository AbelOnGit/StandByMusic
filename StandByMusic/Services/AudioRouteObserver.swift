import AVFoundation
import Combine
import Foundation

enum AudioRouteKind: String {
    case phoneSpeaker
    case airpods
    case bluetooth
    case headphones
    case airplay
    case car
    case other
}

@MainActor
final class AudioRouteObserver: ObservableObject {
    @Published private(set) var currentName = "iPhone Speaker"
    @Published private(set) var kind: AudioRouteKind = .phoneSpeaker

    private let audioSession = AVAudioSession.sharedInstance()
    private var routeChangeObserver: NSObjectProtocol?

    init() {
        refreshRoute()
        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: audioSession,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshRoute()
            }
        }
    }

    deinit {
        if let routeChangeObserver {
            NotificationCenter.default.removeObserver(routeChangeObserver)
        }
    }

    func refreshRoute() {
        guard let output = audioSession.currentRoute.outputs.first else {
            currentName = "iPhone Speaker"
            kind = .phoneSpeaker
            return
        }

        let lowerName = output.portName.lowercased()
        currentName = output.portType == .builtInSpeaker || output.portType == .builtInReceiver
            ? "iPhone Speaker"
            : output.portName

        if output.portType == .builtInSpeaker || output.portType == .builtInReceiver {
            kind = .phoneSpeaker
        } else if lowerName.contains("airpods") {
            kind = .airpods
        } else {
            switch output.portType {
            case .bluetoothA2DP, .bluetoothLE, .bluetoothHFP:
                kind = .bluetooth
            case .headphones:
                kind = .headphones
            case .airPlay:
                kind = .airplay
            case .carAudio:
                kind = .car
            default:
                kind = .other
            }
        }
    }
}
