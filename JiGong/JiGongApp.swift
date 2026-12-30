import SwiftUI

@main
struct JiGongApp: App {
    @StateObject private var store = WorkStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Theme.accent)
        }
    }
}
