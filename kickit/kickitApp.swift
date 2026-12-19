//
//  kickitApp.swift
//  kickit
//
//  Created by myle$ on 7/14/24.
//

import SwiftUI

@main
struct kickitApp: App {
    init() {
        // Warm singletons so Game Center auth starts and legacy best-time keys migrate.
        _ = GameCenterManager.shared
        _ = ProgressionStore.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
