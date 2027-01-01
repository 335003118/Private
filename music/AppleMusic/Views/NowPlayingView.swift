import SwiftUI

/// 全屏播放页：封面、歌词、进度、控制按钮
struct NowPlayingView: View {
    @EnvironmentObject var player: PlayerEngine
    @EnvironmentObject var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    @State private var lines: [LyricLine] = []
    @State private var lyricLoading = false
    @State private var dragging = false
    @State private var dragValue: Double = 0

    var body: some View {
        ZStack {
            backdrop
            if let song = player.current {
                GeometryReader { geo in
                    content(song: song, geo: geo)
                }
            } else {
                VStack(spacing: 14) {
                    Text("还没有在播放的歌曲").foregroundColor(.white.opacity(0.8))
                    Button("关闭") { dismiss() }.foregroundColor(.white)
                }
            }
        }
        .preferredColorScheme(.dark)
        .task(id: player.current?.id) {
            await loadLyric()
        }
    }

    // MARK: - 歌词加载

    private func loadLyric() async {
        let song = player.current
        lines = []
        guard let song else {
            lyricLoading = false
            return
        }
        lyricLoading = true
        let raw = await MusicAPI.lyric(for: song)
        if Task.isCancelled { return }
        if player.current?.id == song.id {
            lines = LyricParser.parse(raw).filter { !$0.text.isEmpty }
        }
        lyricLoading = false
    }

    private var activeIndex: Int {
        guard !lines.isEmpty else { return 0 }
        var idx = 0
        for (i, line) in lines.enumerated() {
            if line.time <= player.currentTime + 0.25 {
                idx = i
            } else {
                break
            }
        }
        return idx
    }

    // MARK: - 背景

    private var backdrop: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.24, green: 0.07, blue: 0.12), Color(red: 0.07, green: 0.06, blue: 0.09)], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [Theme.accent.opacity(0.5), Color.clear], center: .top, startRadius: 10, endRadius: 400)
        }
        .ignoresSafeArea()
    }

    // MARK: - 主体

    private func content(song: Song, geo: GeometryProxy) -> some View {
        let artSize = max(130, min(geo.size.width - 80, geo.size.height * 0.34))
        let idx = player.queue.firstIndex(where: { $0.id == song.id })
        return VStack(spacing: 0) {
            topBar(song: song, index: idx)
            Spacer(minLength: 6)
            ArtworkView(urlString: song.coverURL, corner: 18)
                .frame(width: artSize, height: artSize)
                .shadow(color: Color.black.opacity(0.5), radius: 26, x: 0, y: 14)
                .scaleEffect(player.isPlaying ? 1.0 : 0.94)
                .animation(.spring(response: 0.45, dampingFraction: 0.8), value: player.isPlaying)
            Spacer(minLength: 10)
            titleRow(song: song)
            lyricArea(song: song)
            progressArea
            controls
        }
        .padding(.horizontal, 22)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    private func topBar(song: Song, index: Int?) -> some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.white.opacity(0.9))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            VStack(spacing: 1) {
                Text("正在播放")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))
                if let index, !player.queue.isEmpty {
                    Text("\(index + 1) / \(player.queue.count)")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.45))
                        .monospacedDigit()
                }
            }

            Spacer()

            Button {
                library.toggleFavorite(song)
            } label: {
                Image(systemName: library.isFavorite(song) ? "heart.fill" : "heart")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(library.isFavorite(song) ? Theme.accent : Color.white.opacity(0.9))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func titleRow(song: Song) -> some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(song.title)
                    .font(.system(size: 21, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(song.artist)
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.7))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 3) {
                Text(song.source.displayName)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.15))
                    .clipShape(Capsule())
                if let lic = song.license, !lic.isEmpty {
                    Text(lic)
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.45))
                        .lineLimit(1)
                        .frame(maxWidth: 120, alignment: .trailing)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 歌词

    @ViewBuilder private func lyricArea(song: Song) -> some View {
        if !lines.isEmpty {
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 12) {
                        ForEach(lines) { line in
                            let active = (line.id == activeIndex)
                            Text(line.text)
                                .font(.system(size: active ? 17 : 14, weight: active ? .semibold : .regular))
                                .foregroundColor(active ? Color.white : Color.white.opacity(0.4))
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .id(line.id)
                        }
                    }
                    .padding(.vertical, 56)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 136)
                .mask(
                    LinearGradient(stops: [
                        .init(color: Color.clear, location: 0.0),
                        .init(color: Color.black, location: 0.22),
                        .init(color: Color.black, location: 0.78),
                        .init(color: Color.clear, location: 1.0)
                    ], startPoint: .top, endPoint: .bottom)
                )
                .onChange(of: activeIndex) { idx in
                    withAnimation(.easeInOut(duration: 0.35)) {
                        proxy.scrollTo(idx, anchor: .center)
                    }
                }
            }
        } else if lyricLoading {
            HStack(spacing: 8) {
                ProgressView().tint(.white.opacity(0.7))
                Text("歌词加载中…")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.5))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 136)
        } else {
            Text(song.source == .netease ? "暂无歌词" : "\(song.source.displayName) 暂不提供歌词")
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.45))
                .frame(maxWidth: .infinity)
                .frame(height: 136)
        }
    }

    // MARK: - 进度

    private var progressArea: some View {
        let total = max(player.duration, 0.01)
        let shown = dragging ? dragValue : min(player.currentTime, total)
        return VStack(spacing: 2) {
            Slider(value: Binding(get: {
                shown
            }, set: { newValue in
                dragging = true
                dragValue = newValue
            }), in: 0...total, onEditingChanged: { editing in
                if editing {
                    dragging = true
                } else {
                    player.seek(to: dragValue)
                    dragging = false
                }
            })
            .tint(Color.white.opacity(0.92))

            HStack {
                Text(Format.time(shown))
                Spacer()
                Text("-" + Format.time(max(0, total - shown)))
            }
            .font(.system(size: 11))
            .foregroundColor(.white.opacity(0.55))
            .monospacedDigit()
        }
        .padding(.top, 2)
    }

    // MARK: - 控制按钮

    private var controls: some View {
        HStack(spacing: 14) {
            Button {
                player.toggleShuffle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(player.shuffle ? Theme.accent : Color.white.opacity(0.8))
                    .frame(width: 42, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                player.previous()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 50, height: 50)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                player.togglePlay()
            } label: {
                ZStack {
                    if player.isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 29, weight: .semibold))
                            .foregroundColor(.white)
                    }
                }
                .frame(width: 72, height: 72)
                .background(Theme.accent)
                .clipShape(Circle())
                .shadow(color: Theme.accent.opacity(0.5), radius: 14, x: 0, y: 7)
            }
            .buttonStyle(.plain)

            Button {
                player.next()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 25, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 50, height: 50)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                player.cycleRepeat()
            } label: {
                Image(systemName: player.repeatMode == .one ? "repeat.1" : "repeat")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(player.repeatMode == .off ? Color.white.opacity(0.45) : Theme.accent)
                    .frame(width: 42, height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 6)
    }
}
