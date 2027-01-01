import SwiftUI

@MainActor
final class DiscoverViewModel: ObservableObject {
    @Published var playlists: [PlaylistInfo] = []
    @Published var charts: [PlaylistInfo] = []
    @Published var latest: [Song] = []
    @Published var isLoading = false
    @Published var errorText: String?

    private var loaded = false

    func load(force: Bool = false) async {
        if isLoading { return }
        if loaded && !force { return }
        isLoading = true
        errorText = nil

        let p: [PlaylistInfo]? = try? await NetEaseAPI.recommendPlaylists(limit: 8)
        let t: [PlaylistInfo]? = try? await NetEaseAPI.toplists()
        let l: [Song]? = try? await CCMixterAPI.latest(limit: 30)

        if let p { playlists = p }
        if let t { charts = t }
        if let l { latest = l }
        if p == nil && t == nil && l == nil {
            errorText = "加载失败，请检查网络后重试"
        }
        loaded = true
        isLoading = false
    }
}

struct DiscoverView: View {
    @StateObject private var vm = DiscoverViewModel()
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if let err = vm.errorText {
                        errorBanner(err)
                    }
                    if vm.isLoading && vm.playlists.isEmpty && vm.charts.isEmpty && vm.latest.isEmpty {
                        loadingView
                    }
                    if !vm.playlists.isEmpty { recommendSection }
                    if !vm.charts.isEmpty { chartSection }
                    if !vm.latest.isEmpty { latestSection }
                    footerNote
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("发现")
            .navigationDestination(for: PlaylistInfo.self) { info in
                PlaylistDetailView(info: info)
            }
            .refreshable { await vm.load(force: true) }
            .task { await vm.load() }
        }
    }

    // MARK: - 推荐歌单

    private var recommendSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "推荐歌单", subtitle: "网易云 · 公开免费曲目")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(vm.playlists) { pl in
                        NavigationLink(value: pl) {
                            VStack(alignment: .leading, spacing: 6) {
                                ArtworkView(urlString: pl.coverURL, corner: 12)
                                    .frame(width: 140, height: 140)
                                Text(pl.title)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.primary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                    .frame(width: 140, alignment: .leading)
                                Text(pl.subtitle)
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - 热门榜单

    private var chartSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "热门榜单", subtitle: "点进去按榜单顺序播放")
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(vm.charts) { c in
                    NavigationLink(value: c) {
                        VStack(alignment: .leading, spacing: 6) {
                            ArtworkView(urlString: c.coverURL, corner: 12)
                                .frame(maxWidth: .infinity)
                            Text(c.title)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                            Text(c.subtitle)
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - ccMixter 最新上传

    private var latestSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                SectionHeader(title: "ccMixter 最新上传", subtitle: "CC 授权 · 可免费收听")
                NavigationLink(value: PlaylistInfo.ccLatest) {
                    Text("查看全部")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Theme.accent)
                }
                .buttonStyle(.plain)
            }
            SongListView(songs: vm.latest)
        }
    }

    // MARK: - 其他

    private var loadingView: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("正在加载…").font(.subheadline).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
            Text(text).font(.footnote).foregroundColor(.secondary)
            Spacer(minLength: 0)
            Button("重试") {
                Task { await vm.load(force: true) }
            }
            .font(.system(size: 13, weight: .bold))
            .foregroundColor(Theme.accent)
        }
        .padding(12)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var footerNote: some View {
        Text("这里只播放各平台公开的免费曲目和 CC 授权音乐，VIP / 付费内容不会提供。")
            .font(.system(size: 12))
            .foregroundColor(.secondary)
            .padding(.top, 4)
    }
}
