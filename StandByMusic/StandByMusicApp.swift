import SwiftUI
import UIKit

@main
struct StandByMusicApp: App {
    @StateObject private var volumeController = VolumeController()
    @StateObject private var audioRouteObserver = AudioRouteObserver()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(volumeController)
                .environmentObject(audioRouteObserver)
        }
    }
}
