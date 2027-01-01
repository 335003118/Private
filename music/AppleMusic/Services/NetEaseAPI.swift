import Foundation

/// 网易云音乐公开接口（只取公开可播的免费曲目，VIP / 付费专辑会标灰不可播）
enum NetEaseAPI {
    private static let referer = "https://music.163.com/"

    // MARK: - 搜索

    static func search(keyword: String, offset: Int = 0, limit: Int = 30) async throws -> (songs: [Song], total: Int) {
        let url = "https://music.163.com/api/cloudsearch/pc?s=\(Net.encode(keyword))&type=1&limit=\(limit)&offset=\(offset)"
        let obj = try await Net.json(from: url, referer: referer)
        guard let root = obj as? [String: Any] else { throw NetError.decode }
        let result = root["result"] as? [String: Any] ?? [:]
        let arr = result["songs"] as? [[String: Any]] ?? []
        let total = intValue(result["songCount"])
        var songs: [Song] = []
        for item in arr {
            if let s = parseSong(item) { songs.append(s) }
        }
        return (songs, total > 0 ? total : songs.count)
    }

    // MARK: - 排行榜

    static func toplists() async throws -> [PlaylistInfo] {
        let obj = try await Net.json(from: "https://music.163.com/api/toplist", referer: referer)
        guard let root = obj as? [String: Any], let list = root["list"] as? [[String: Any]] else {
            throw NetError.decode
        }
        var out: [PlaylistInfo] = []
        for item in list.prefix(12) {
            let idStr = "\(intValue(item["id"]))"
            guard idStr != "0" else { continue }
            let name = item["name"] as? String ?? "排行榜"
            let cover = httpsURLString(item["coverImgUrl"] as? String)
            let update = item["updateFrequency"] as? String ?? ""
            out.append(PlaylistInfo(id: "ne-chart-\(idStr)",
                                    source: .netease,
                                    remoteID: idStr,
                                    title: name,
                                    subtitle: update,
                                    coverURL: cover,
                                    kind: .chart))
        }
        return out
    }

    // MARK: - 推荐歌单

    static func recommendPlaylists(limit: Int = 8) async throws -> [PlaylistInfo] {
        let url = "https://music.163.com/api/personalized/playlist?limit=\(limit)"
        let obj = try await Net.json(from: url, referer: referer)
        guard let root = obj as? [String: Any], let list = root["result"] as? [[String: Any]] else {
            throw NetError.decode
        }
        var out: [PlaylistInfo] = []
        for item in list {
            let idStr = "\(intValue(item["id"]))"
            guard idStr != "0" else { continue }
            let name = item["name"] as? String ?? "歌单"
            let pic = httpsURLString(item["picUrl"] as? String)
            let count = intValue(item["playCount"])
            out.append(PlaylistInfo(id: "ne-pl-\(idStr)",
                                    source: .netease,
                                    remoteID: idStr,
                                    title: name,
                                    subtitle: "播放 \(Format.count(count))",
                                    coverURL: pic,
                                    kind: .recommend))
        }
        return out
    }

    // MARK: - 榜单 / 歌单详情

    static func playlistSongs(id: String) async throws -> [Song] {
        let url = "https://music.163.com/api/playlist/detail?id=\(id)"
        let obj = try await Net.json(from: url, referer: referer)
        guard let root = obj as? [String: Any], let result = root["result"] as? [String: Any] else {
            throw NetError.decode
        }
        let tracks = result["tracks"] as? [[String: Any]] ?? []
        return tracks.compactMap { parseSong($0) }
    }

    // MARK: - 歌词

    static func lyric(id: String) async throws -> String {
        let url = "https://music.163.com/api/song/lyric?id=\(id)&lv=-1&kv=-1&tv=-1"
        let obj = try await Net.json(from: url, referer: referer)
        guard let root = obj as? [String: Any],
              let lrc = root["lrc"] as? [String: Any],
              let text = lrc["lyric"] as? String else {
            return ""
        }
        return text
    }

    // MARK: - 播放地址（免费曲目会 302 到 mp3 直链；VIP 会 302 到 404 页面）

    static func playURL(id: String) -> URL? {
        URL(string: "https://music.163.com/song/media/outer/url?id=\(id).mp3")
    }

    // MARK: - 解析（同时兼容云搜索的新结构和歌单详情的旧结构）

    private static func parseSong(_ item: [String: Any]) -> Song? {
        let sid = intValue(item["id"])
        guard sid > 0 else { return nil }
        let idStr = "\(sid)"
        let name = item["name"] as? String ?? "未知歌曲"

        var artistNames: [String] = []
        if let ar = item["ar"] as? [[String: Any]] {
            artistNames = ar.compactMap { $0["name"] as? String }
        } else if let artists = item["artists"] as? [[String: Any]] {
            artistNames = artists.compactMap { $0["name"] as? String }
        }

        let album = (item["al"] as? [String: Any]) ?? (item["album"] as? [String: Any]) ?? [:]
        let albumName = album["name"] as? String ?? ""
        var pic = album["picUrl"] as? String ?? ""
        if pic.isEmpty { pic = album["blurPicUrl"] as? String ?? "" }
        pic = httpsURLString(pic) ?? ""

        let fee = intValue(item["fee"])
        let locked = (fee == 1 || fee == 4)

        var duration = 0.0
        if item["dt"] != nil {
            duration = doubleValue(item["dt"]) / 1000.0
        } else if item["duration"] != nil {
            duration = doubleValue(item["duration"]) / 1000.0
        }

        return Song(id: "ne-\(idStr)",
                    source: .netease,
                    sourceID: idStr,
                    title: name,
                    artist: artistNames.isEmpty ? "未知歌手" : artistNames.joined(separator: " / "),
                    album: albumName,
                    coverURL: pic.isEmpty ? nil : pic,
                    duration: duration,
                    locked: locked,
                    directURL: nil,
                    license: nil)
    }
}
