import SwiftUI

@MainActor
final class PlaylistDetailViewModel: ObservableObject {
    @Published var songs: [Song] = []
    @Published var isLoading = false
    @Published var errorText: String?

    func load(info: PlaylistInfo) async {
        if isLoading { return }
        isLoading = true
        errorText = nil
        do {
            let list = try await MusicAPI.songs(for: info)
            songs = list
            if list.isEmpty { errorText = "这个歌单暂时是空的" }
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? "加载失败，请稍后再试"
        }
        isLoading = false
    }
}

struct PlaylistDetailView: View {
    let info: PlaylistInfo
    @StateObject private var vm = PlaylistDetailViewModel()
    @EnvironmentObject var player: PlayerEngine

    private var playableSongs: [Song] { vm.songs.filter { !$0.locked } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if let err = vm.errorText, vm.songs.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                        Text(err).font(.footnote).foregroundColor(.secondary)
                        Spacer(minLength: 0)
                        Button("重试") { Task { await vm.load(info: info) } }
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Theme.accent)
                    }
                    .padding(12)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                if vm.isLoading && vm.songs.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("正在加载歌曲…").font(.subheadline).foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                }
                if !vm.songs.isEmpty {
                    SongListView(songs: vm.songs)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(info.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await vm.load(info: info) }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            ArtworkView(urlString: info.coverURL, corner: 12)
                .frame(width: 110, height: 110)
            VStack(alignment: .leading, spacing: 6) {
                Text(info.title)
                    .font(.system(size: 18, weight: .bold))
                    .lineLimit(3)
                Text(info.subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Text("共 \(vm.songs.count) 首")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                Button {
                    playAll()
                } label: {
                    Label("播放全部", systemImage: "play.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Theme.accent)
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(playableSongs.isEmpty)
                .opacity(playableSongs.isEmpty ? 0.5 : 1)
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 8)
    }

    private func playAll() {
        guard let first = playableSongs.first else { return }
        player.play(first, in: vm.songs)
    }
}
