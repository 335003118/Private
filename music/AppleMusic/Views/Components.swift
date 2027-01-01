import SwiftUI

/// 封面：没有图时用红粉渐变 + 音符占位；宽度由外部 frame 决定
struct ArtworkView: View {
    let urlString: String?
    var corner: CGFloat = 8

    var body: some View {
        Rectangle()
            .fill(Color.clear)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                content
            }
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }

    @ViewBuilder private var content: some View {
        if let s = urlString, let url = URL(string: s) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFill()
                default:
                    placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [Theme.accent.opacity(0.88), Theme.accentDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: "music.note")
                    .font(.system(size: max(10, geo.size.width * 0.34), weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
            }
        }
    }
}

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 19, weight: .bold))
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle).font(.system(size: 12)).foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// 小标签：CC / VIP / 音源
struct TagBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
    }
}

struct SongRow: View {
    @EnvironmentObject var player: PlayerEngine
    let song: Song
    let songs: [Song]
    var onLockedTap: ((Song) -> Void)? = nil

    private var isCurrent: Bool { player.current?.id == song.id }

    var body: some View {
        Button {
            handleTap()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    ArtworkView(urlString: song.coverURL, corner: 8)
                        .frame(width: 52, height: 52)
                    if song.locked {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.black.opacity(0.5))
                            .frame(width: 52, height: 52)
                        Image(systemName: "lock.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 5) {
                        Text(song.title)
                            .font(.system(size: 15, weight: isCurrent ? .semibold : .regular))
                            .foregroundColor(rowTitleColor)
                            .lineLimit(1)
                        if song.source == .ccmixter {
                            TagBadge(text: "CC", color: Theme.green)
                        }
                        if song.locked {
                            TagBadge(text: "VIP", color: .orange)
                        }
                    }
                    Text(subtitleText)
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if isCurrent {
                    Image(systemName: player.isPlaying ? "waveform" : "pause.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.accent)
                } else if song.duration > 0 {
                    Text(Format.time(song.duration))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }
            }
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(song.locked ? 0.75 : 1)
    }

    private var rowTitleColor: Color {
        if song.locked { return .secondary }
        return isCurrent ? Theme.accent : .primary
    }

    private var subtitleText: String {
        var parts: [String] = [song.artist]
        if !song.album.isEmpty { parts.append(song.album) }
        if let lic = song.license, !lic.isEmpty { parts.append(lic) }
        return parts.joined(separator: " · ")
    }

    private func handleTap() {
        if song.locked {
            if let cb = onLockedTap {
                cb(song)
            } else {
                player.errorMessage = "这首歌需要 VIP 或付费专辑，未登录账号无法播放"
            }
        } else {
            player.play(song, in: songs)
        }
    }
}

/// 一列歌曲 + 锁歌提示
struct SongListView: View {
    let songs: [Song]
    @State private var lockedSong: Song?
    @State private var showLockedAlert = false

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(songs.indices, id: \.self) { i in
                let song = songs[i]
                SongRow(song: song, songs: songs) { locked in
                    lockedSong = locked
                    showLockedAlert = true
                }
                if i < songs.count - 1 {
                    Divider().padding(.leading, 64)
                }
            }
        }
        .alert("无法播放", isPresented: $showLockedAlert) {
            Button("知道了", role: .cancel) { }
        } message: {
            Text("《\(lockedSong?.title ?? "")》需要 VIP 或付费专辑，未登录账号无法播放。换一首公开免费或带 CC 标记的歌曲吧。")
        }
    }
}
