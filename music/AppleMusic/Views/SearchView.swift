import SwiftUI

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var keyword: String = ""
    @Published var source: MusicSource = .netease
    @Published var songs: [Song] = []
    @Published var total: Int = 0
    @Published var isLoading = false
    @Published var errorText: String?
    @Published var hasSearched = false

    private var offset = 0
    private var task: Task<Void, Never>?

    func search(keyword raw: String) {
        let kw = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !kw.isEmpty else { return }
        task?.cancel()
        keyword = kw
        songs = []
        offset = 0
        total = 0
        errorText = nil
        hasSearched = true
        isLoading = true
        let src = source
        task = Task { [weak self] in
            do {
                var result: [Song] = []
                var count = 0
                switch src {
                case .netease:
                    let r = try await NetEaseAPI.search(keyword: kw, offset: 0, limit: 30)
                    result = r.songs
                    count = r.total
                case .kuwo:
                    result = try await KuwoAPI.search(keyword: kw)
                    count = result.count
                case .ccmixter:
                    result = try await CCMixterAPI.search(keyword: kw)
                    count = result.count
                }
                if Task.isCancelled { return }
                await MainActor.run {
                    guard let self = self, self.source == src, self.keyword == kw else { return }
                    self.songs = result
                    self.total = count
                    self.offset = result.count
                    self.isLoading = false
                    if result.isEmpty { self.errorText = "没有找到相关歌曲，换个关键词或音源试试" }
                }
            } catch {
                if Task.isCancelled { return }
                await MainActor.run {
                    guard let self = self, self.source == src, self.keyword == kw else { return }
                    self.isLoading = false
                    self.errorText = "搜索失败：\((error as? LocalizedError)?.errorDescription ?? "请稍后再试")"
                }
            }
        }
    }

    func loadMore() {
        guard source == .netease, !isLoading, hasSearched, songs.count < total else { return }
        let kw = keyword
        let src = source
        let nextOffset = offset
        isLoading = true
        Task { [weak self] in
            do {
                let r = try await NetEaseAPI.search(keyword: kw, offset: nextOffset, limit: 30)
                await MainActor.run {
                    guard let self = self, self.source == src, self.keyword == kw else { return }
                    let existing = Set(self.songs.map { $0.id })
                    self.songs.append(contentsOf: r.songs.filter { !existing.contains($0.id) })
                    self.total = r.total
                    self.offset = nextOffset + r.songs.count
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    guard let self = self else { return }
                    self.isLoading = false
                }
            }
        }
    }

    func clear() {
        task?.cancel()
        songs = []
        total = 0
        offset = 0
        errorText = nil
        hasSearched = false
        isLoading = false
    }
}

struct SearchView: View {
    @EnvironmentObject var player: PlayerEngine
    @EnvironmentObject var library: LibraryStore
    @StateObject private var vm = SearchViewModel()
    @State private var query = ""
    @State private var lockedSong: Song?
    @State private var showLockedAlert = false

    private let chipColumns = [GridItem(.adaptive(minimum: 84), spacing: 8, alignment: .leading)]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("音源", selection: $vm.source) {
                    ForEach(MusicSource.allCases) { s in
                        Text(s.displayName).tag(s)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 6)

                content
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("搜索")
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "歌曲 / 歌手 / 专辑")
            .onSubmit(of: .search) {
                library.addSearch(query)
                vm.search(keyword: query)
            }
            .onChange(of: vm.source) { _ in
                if vm.hasSearched && !vm.keyword.isEmpty {
                    vm.search(keyword: vm.keyword)
                }
            }
            .alert("无法播放", isPresented: $showLockedAlert) {
                Button("知道了", role: .cancel) { }
            } message: {
                Text("《\(lockedSong?.title ?? "")》需要 VIP 或付费专辑，未登录账号无法播放。换一首公开免费或带 CC 标记的歌曲吧。")
            }
        }
    }

    // MARK: - 内容区

    @ViewBuilder private var content: some View {
        if vm.songs.isEmpty {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if vm.isLoading {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("正在搜索「\(vm.keyword)」…").font(.subheadline).foregroundColor(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 50)
                    } else if vm.hasSearched {
                        emptyState(vm.errorText ?? "没有找到相关歌曲")
                    } else {
                        historySection
                        tipsSection
                    }
                }
                .padding(16)
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    HStack(spacing: 6) {
                        Text("\(vm.source.displayName) · \(vm.source.tagline) · 共 \(vm.total) 首")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        Spacer(minLength: 0)
                    }
                    .padding(.bottom, 4)

                    ForEach(vm.songs.indices, id: \.self) { i in
                        let song = vm.songs[i]
                        SongRow(song: song, songs: vm.songs) { locked in
                            lockedSong = locked
                            showLockedAlert = true
                        }
                        if i < vm.songs.count - 1 {
                            Divider().padding(.leading, 64)
                        }
                    }

                    if vm.source == .netease && vm.songs.count < vm.total {
                        Button {
                            vm.loadMore()
                        } label: {
                            HStack(spacing: 8) {
                                if vm.isLoading { ProgressView() }
                                Text(vm.isLoading ? "加载中…" : "加载更多")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(Theme.accent)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    Text("只展示公开免费曲目；VIP / 付费专辑会变灰并标 VIP，不能播放。")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
    }

    // MARK: - 搜索历史

    @ViewBuilder private var historySection: some View {
        if !library.searches.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("搜索历史").font(.system(size: 17, weight: .bold))
                    Spacer()
                    Button("清空") { library.clearSearches() }
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                }
                LazyVGrid(columns: chipColumns, alignment: .leading, spacing: 8) {
                    ForEach(library.searches, id: \.self) { item in
                        Button {
                            query = item
                            vm.search(keyword: item)
                        } label: {
                            Text(item)
                                .font(.system(size: 13))
                                .foregroundColor(.primary)
                                .lineLimit(1)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .frame(maxWidth: .infinity)
                                .background(Theme.card)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var tipsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("音源说明").font(.system(size: 17, weight: .bold))
            tipRow(icon: "music.note.list",
                   title: "网易云 / 酷我",
                   text: "只播放公开的免费曲目。标 VIP 的歌需要会员，这里会变灰、不能播放。")
            tipRow(icon: "c.circle",
                   title: "ccMixter",
                   text: "全部是 Creative Commons（知识共享）授权的免费音乐，可以放心听。")
            Text("试试搜「周杰伦」「晴天」「钢琴」「吉他」……搜不到就换个音源。")
                .font(.system(size: 12))
                .foregroundColor(.secondary)
        }
    }

    private func tipRow(icon: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Theme.accent)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(text).font(.system(size: 12)).foregroundColor(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func emptyState(_ text: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 34))
                .foregroundColor(.secondary)
            Text(text)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            if !vm.keyword.isEmpty {
                Button("重新搜索") { vm.search(keyword: vm.keyword) }
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.accent)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
        .padding(.horizontal, 20)
    }
}
