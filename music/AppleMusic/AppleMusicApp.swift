import SwiftUI

@main
struct AppleMusicApp: App {
    @StateObject private var player = PlayerEngine()
    @StateObject private var library = LibraryStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(player)
                .environmentObject(library)
        }
    }
}
