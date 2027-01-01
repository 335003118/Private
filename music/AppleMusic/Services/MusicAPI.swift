import Foundation

/// 三个音源的统一入口
enum MusicAPI {

    /// 搜索
    static func search(keyword: String, source: MusicSource) async throws -> [Song] {
        switch source {
        case .netease:
            return try await NetEaseAPI.search(keyword: keyword).songs
        case .kuwo:
            return try await KuwoAPI.search(keyword: keyword)
        case .ccmixter:
            return try await CCMixterAPI.search(keyword: keyword)
        }
    }

    /// 榜单 / 歌单里的歌曲
    static func songs(for info: PlaylistInfo) async throws -> [Song] {
        switch info.kind {
        case .chart, .recommend:
            return try await NetEaseAPI.playlistSongs(id: info.remoteID)
        case .ccmixter:
            return try await CCMixterAPI.latest()
        }
    }

    /// 歌词（只有网易云有）
    static func lyric(for song: Song) async -> String {
        guard song.source == .netease else { return "" }
        return (try? await NetEaseAPI.lyric(id: song.sourceID)) ?? ""
    }

    /// 解析可播放的音频地址
    static func playURL(for song: Song) async throws -> URL {
        if let direct = song.directURL, let u = URL(string: direct), !direct.isEmpty {
            return u
        }
        switch song.source {
        case .netease:
            guard let u = NetEaseAPI.playURL(id: song.sourceID) else { throw NetError.badURL }
            return u
        case .kuwo:
            return try await KuwoAPI.playURL(rid: song.sourceID)
        case .ccmixter:
            throw NetError.empty
        }
    }

    /// 播放时要带的请求头（ccMixter 必须带 Referer，否则 403）
    static func requestHeaders(for song: Song) -> [String: String] {
        switch song.source {
        case .ccmixter:
            return ["Referer": "https://ccmixter.org/", "User-Agent": Net.userAgent]
        default:
            return [:]
        }
    }
}
