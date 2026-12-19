import SwiftUI
import SpriteKit

struct ContentView: View {
    @ObservedObject private var progression = ProgressionStore.shared
    @State private var showUnlockables = false
    @State private var sharePayload: ShareCardPayload?
    @State private var scene: SKScene = {
        let scene = MainMenuScene()
        scene.scaleMode = .resizeFill
        return scene
    }()

    var body: some View {
        SpriteView(scene: scene)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
            .sheet(isPresented: $showUnlockables) {
                UnlockablesView()
            }
            .sheet(item: $sharePayload) { payload in
                ShareCardShareSheet(payload: payload)
            }
            .onReceive(NotificationCenter.default.publisher(for: .showUnlockables)) { _ in
                showUnlockables = true
            }
            .onReceive(NotificationCenter.default.publisher(for: .presentShareCard)) { notification in
                if let payload = notification.object as? ShareCardPayload {
                    sharePayload = payload
                }
            }
            // Keep ProgressionStore alive / observed for unlock refreshes.
            .onAppear {
                _ = progression.bestScore
                _ = GameCenterManager.shared
            }
    }
}

extension Notification.Name {
    static let presentShareCard = Notification.Name("presentShareCard")
}
