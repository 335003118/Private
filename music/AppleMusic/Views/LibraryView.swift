import SwiftUI

enum LibraryRoute: Hashable {
    case favorites
    case recent
}

struct LibraryView: View {
    @EnvironmentObject var library: LibraryStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 12) {
                        statCard(title: "我喜欢", count: library.favorites.count, icon: "heart.fill", color: Theme.accent, route: .favorites)
                        statCard(title: "最近播放", count: library.recent.count, icon: "clock.fill", color: .orange, route: .recent)
                    }

                    if !library.favorites.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                SectionHeader(title: "我喜欢")
                                NavigationLink(value: LibraryRoute.favorites) {
                                    Text("全部").font(.system(size: 13, weight: .medium)).foregroundColor(Theme.accent)
                                }
                                .buttonStyle(.plain)
                            }
                            SongListView(songs: Array(library.favorites.prefix(5)))
                        }
                    }

                    if !library.recent.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                SectionHeader(title: "最近播放")
                                NavigationLink(value: LibraryRoute.recent) {
                                    Text("全部").font(.system(size: 13, weight: .medium)).foregroundColor(Theme.accent)
                                }
                                .buttonStyle(.plain)
                            }
                            SongListView(songs: Array(library.recent.prefix(5)))
                        }
                    }

                    if library.favorites.isEmpty && library.recent.isEmpty {
                        emptyHint
                    }

                    noteCard
                }
                .padding(16)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("资料库")
            .navigationDestination(for: LibraryRoute.self) { route in
                switch route {
                case .favorites:
                    SongListPage(title: "我喜欢",
                                 songs: library.favorites,
                                 emptyText: "还没有喜欢的歌。\n在播放页点 ♥ 就能收藏到这里。",
                                 clearTitle: nil,
                                 clearAction: nil)
                case .recent:
                    SongListPage(title: "最近播放",
                                 songs: library.recent,
                                 emptyText: "还没有播放记录。",
                                 clearTitle: "清空",
                                 clearAction: { library.clearRecent() })
                }
            }
        }
    }

    private func statCard(title: String, count: Int, icon: String, color: Color, route: LibraryRoute) -> some View {
        NavigationLink(value: route) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(color)
                Text("\(count)")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.primary)
                    .monospacedDigit()
                Text(title)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var emptyHint: some View {
        VStack(spacing: 8) {
            Image(systemName: "heart.text.square")
                .font(.system(size: 32))
                .foregroundColor(.secondary)
            Text("去「发现」或「搜索」找几首歌吧")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 26)
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("说明").font(.system(size: 13, weight: .semibold))
            Text("资料库只保存在这台手机上，不上传云端。删除 App 后记录会被清掉。\n音乐来自网易云 / 酷我的公开免费接口与 ccMixter（CC 授权），VIP 和付费内容不提供。")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// 我喜欢 / 最近播放 的完整列表页
struct SongListPage: View {
    let title: String
    let songs: [Song]
    let emptyText: String
    var clearTitle: String? = nil
    var clearAction: (() -> Void)? = nil

    @EnvironmentObject var player: PlayerEngine

    private var playable: [Song] { songs.filter { !$0.locked } }

    var body: some View {
        ScrollView {
            if songs.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 34))
                        .foregroundColor(.secondary)
                    Text(emptyText)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(4)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 90)
                .padding(.horizontal, 28)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        if let first = playable.first {
                            player.play(first, in: songs)
                        }
                    } label: {
                        Label("播放全部（\(songs.count)）", systemImage: "play.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(Theme.accent)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(playable.isEmpty)
                    .opacity(playable.isEmpty ? 0.5 : 1)

                    SongListView(songs: songs)
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if let clearTitle, let clearAction {
                    Button(clearTitle) {
                        clearAction()
                    }
                    .font(.system(size: 14))
                    .foregroundColor(.red)
                }
            }
        }
    }
}
