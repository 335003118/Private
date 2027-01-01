import Foundation

/// ccMixter：知识共享（Creative Commons）授权的免费音乐社区
enum CCMixterAPI {
    private static let referer = "https://ccmixter.org/"

    /// 搜索
    static func search(keyword: String, limit: Int = 30) async throws -> [Song] {
        let url = "https://ccmixter.org/api/query?f=json&limit=\(limit)&search=\(Net.encode(keyword))"
        return try await fetch(url)
    }

    /// 最新上传（默认就是按时间倒序）
    static func latest(limit: Int = 30) async throws -> [Song] {
        let url = "https://ccmixter.org/api/query?f=json&limit=\(limit)"
        return try await fetch(url)
    }

    private static func fetch(_ url: String) async throws -> [Song] {
        let obj = try await Net.json(from: url, referer: referer, timeout: 20)
        guard let arr = obj as? [[String: Any]] else { throw NetError.decode }
        return arr.compactMap(parseSong)
    }

    private static func parseSong(_ item: [String: Any]) -> Song? {
        let uid = intValue(item["upload_id"])
        guard uid > 0 else { return nil }
        let name = item["upload_name"] as? String ?? "未命名"
        let user = (item["user_name"] as? String) ?? (item["user_real_name"] as? String) ?? "ccMixter 作者"
        let license = item["license_name"] as? String
        let files = item["files"] as? [[String: Any]] ?? []

        var chosenURL: String? = nil
        var chosenMP3 = false
        var duration = 0.0
        for f in files {
            guard let dl = f["download_url"] as? String, !dl.isEmpty else { continue }
            let info = f["file_format_info"] as? [String: Any] ?? [:]
            let media = info["media-type"] as? String ?? ""
            let isAudio = media.contains("audio") || dl.lowercased().hasSuffix(".mp3") || dl.lowercased().hasSuffix(".m4a")
            guard isAudio else { continue }
            let isMP3 = dl.lowercased().hasSuffix(".mp3")
            if chosenURL == nil || (isMP3 && !chosenMP3) {
                chosenURL = dl
                chosenMP3 = isMP3
                duration = parseDuration(info["ps"] as? String ?? "")
            }
        }
        guard let url = chosenURL else { return nil }
        return Song(id: "cc-\(uid)",
                    source: .ccmixter,
                    sourceID: "\(uid)",
                    title: name,
                    artist: user,
                    album: "",
                    coverURL: nil,
                    duration: duration,
                    locked: false,
                    directURL: url,
                    license: license)
    }

    private static func parseDuration(_ ps: String) -> Double {
        let parts = ps.components(separatedBy: ":")
        var total = 0.0
        for p in parts {
            if let v = Double(p) { total = total * 60 + v }
        }
        return total
    }
}
