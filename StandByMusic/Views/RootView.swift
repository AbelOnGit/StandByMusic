import SwiftUI
import UIKit

struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var volumeController: VolumeController
    @AppStorage("skippedSpotifyLogin") private var skippedSpotifyLogin = false
    @StateObject private var store = NowPlayingStore()
    @State private var isLoginSheetPresented = false

    var body: some View {
        Group {
            if !store.isSpotifyLoggedIn && !skippedSpotifyLogin {
                LoginView(
                    store: store,
                    onSkip: { skippedSpotifyLogin = true },
                    onSuccess: {}
                )
            } else {
                StandByView(store: store) {
                    isLoginSheetPresented = true
                }
            }
        }
        .task {
            await store.start()
        }
        .sheet(isPresented: $isLoginSheetPresented) {
            LoginView(
                store: store,
                onSkip: {
                    skippedSpotifyLogin = true
                    isLoginSheetPresented = false
                },
                onSuccess: {
                    isLoginSheetPresented = false
                }
            )
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            volumeController.attachVolumeViewToActiveWindow()
        }
        .onChange(of: scenePhase, initial: false) { _, phase in
            if phase == .active {
                UIApplication.shared.isIdleTimerDisabled = true
                volumeController.attachVolumeViewToActiveWindow()
                store.sceneBecameActive()
            } else if phase == .background {
                UIApplication.shared.isIdleTimerDisabled = false
            }
        }
    }
}
