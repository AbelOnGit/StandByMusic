import AVFoundation
import Combine
import MediaPlayer
import UIKit

@MainActor
final class VolumeController: ObservableObject {
    @Published private(set) var volume: Float = 0
    @Published private(set) var hardwareVolumeChangeCount = 0

    private let audioSession = AVAudioSession.sharedInstance()
    private var volumeObservation: NSKeyValueObservation?
    private var volumeView: MPVolumeView?
    private var pendingVolume: Float?
    private var ignoreKVOUntil = Date.distantPast
    private var attachAttempts = 0

    init() {
        do {
            try audioSession.setCategory(.ambient, options: [.mixWithOthers])
        } catch {
            // Keep the existing audio route if the category cannot be changed.
        }
        do {
            try audioSession.setActive(true)
        } catch {
            // Volume observation can still report the current system value.
        }
        volume = audioSession.outputVolume
        volumeObservation = audioSession.observe(\.outputVolume, options: [.new]) { [weak self] session, _ in
            let value = session.outputVolume
            Task { @MainActor [weak self] in
                self?.acceptSystemVolume(value)
            }
        }
        Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: 500_000_000)
            } catch {
                return
            }
            self?.readCurrentVolume()
        }
    }

    func attachVolumeViewToActiveWindow() {
        guard let window = activeKeyWindow() else {
            scheduleWindowRetry()
            return
        }

        if let volumeView, volumeView.window === window {
            volumeView.layoutIfNeeded()
            if findSlider(in: volumeView) == nil {
                scheduleWindowRetry()
            } else {
                attachAttempts = 0
                applyPendingVolumeIfPossible()
            }
            return
        }

        volumeView?.removeFromSuperview()
        let hiddenView = MPVolumeView(frame: CGRect(x: -100, y: -100, width: 1, height: 1))
        hiddenView.alpha = 0.01
        hiddenView.isUserInteractionEnabled = false
        window.addSubview(hiddenView)
        hiddenView.layoutIfNeeded()
        volumeView = hiddenView
        attachAttempts = 0

        if findSlider(in: hiddenView) == nil {
            scheduleWindowRetry()
        } else {
            applyPendingVolumeIfPossible()
        }
    }

    func setVolume(_ newVolume: Float) {
        let clamped = min(1, max(0, newVolume))
        volume = clamped
        pendingVolume = clamped
        ignoreKVOUntil = Date().addingTimeInterval(0.3)
        attachVolumeViewToActiveWindow()
        applyPendingVolumeIfPossible()
    }

    private func readCurrentVolume() {
        acceptSystemVolume(audioSession.outputVolume)
    }

    private func acceptSystemVolume(_ newVolume: Float) {
        guard Date() >= ignoreKVOUntil else {
            return
        }
        let clamped = min(1, max(0, newVolume))
        guard abs(volume - clamped) > 0.002 else {
            return
        }
        volume = clamped
        pendingVolume = nil
        hardwareVolumeChangeCount += 1
    }

    private func activeKeyWindow() -> UIWindow? {
        let activeScenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
        return activeScenes.flatMap(\.windows).first(where: \.isKeyWindow)
    }

    private func scheduleWindowRetry() {
        guard attachAttempts < 10 else {
            return
        }
        attachAttempts += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            Task { @MainActor [weak self] in
                self?.attachVolumeViewToActiveWindow()
            }
        }
    }

    private func applyPendingVolumeIfPossible() {
        guard
            let pendingVolume,
            let volumeView
        else {
            return
        }
        volumeView.layoutIfNeeded()
        guard let slider = findSlider(in: volumeView) else {
            scheduleWindowRetry()
            return
        }
        slider.value = pendingVolume
        slider.sendActions(for: .valueChanged)
        self.pendingVolume = nil
    }

    private func findSlider(in view: UIView) -> UISlider? {
        if let slider = view as? UISlider {
            return slider
        }
        for subview in view.subviews {
            if let slider = findSlider(in: subview) {
                return slider
            }
        }
        return nil
    }
}
