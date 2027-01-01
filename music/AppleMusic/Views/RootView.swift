import SwiftUI

struct RootView: View {
    @EnvironmentObject var player: PlayerEngine
    @EnvironmentObject var library: LibraryStore

    private var errorBinding: Binding<Bool> {
        Binding(get: { player.errorMessage != nil },
                set: { newValue in
                    if !newValue { player.errorMessage = nil }
                })
    }

    var body: some View {
        TabView {
            DiscoverView()
                .tabItem { Label("发现", systemImage: "square.grid.2x2.fill") }
            SearchView()
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
            LibraryView()
                .tabItem { Label("资料库", systemImage: "music.note.list") }
        }
        .tint(Theme.accent)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MiniPlayerBar()
        }
        .onChange(of: player.current?.id) { _ in
            if let song = player.current {
                library.addRecent(song)
            }
        }
        .alert("播放失败", isPresented: errorBinding) {
            Button("知道了", role: .cancel) { player.errorMessage = nil }
        } message: {
            Text(player.errorMessage ?? "")
        }
    }
}
