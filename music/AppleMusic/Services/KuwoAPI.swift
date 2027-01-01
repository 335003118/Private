import Foundation

/// 酷我音乐公开搜索 / 免费试听接口
enum KuwoAPI {

    // MARK: - 搜索

    static func search(keyword: String, page: Int = 0, size: Int = 30) async throws -> [Song] {
        let url = "http://search.kuwo.cn/r.s?all=\(Net.encode(keyword))&ft=music&itemset=web_2013&client=kt&pn=\(page)&rn=\(size)&rformat=json&encoding=utf8"
        let text = try await Net.text(from: url)
        return parseList(text)
    }

    // MARK: - 播放地址

    static func playURL(rid: String) async throws -> URL {
        let url = "http://antiserver.kuwo.cn/anti.s?type=convert_url&format=mp3&response=url&rid=MUSIC_\(rid)"
        let text = try await Net.text(from: url)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("http"), let u = URL(string: trimmed) else { throw NetError.empty }
        return u
    }

    // MARK: - 解析（酷我返回的是单引号伪 JSON，这里按字段提取）

    private static func parseList(_ text: String) -> [Song] {
        var songs: [Song] = []
        let chunks = text.components(separatedBy: "{'AARTIST':")
        if chunks.count <= 1 { return [] }
        for i in 1..<chunks.count {
            if i >= 40 { break }
            let body = "{'AARTIST':" + chunks[i]
            let name = clean(field("SONGNAME", in: body))
            let artist = clean(field("ARTIST", in: body))
            let album = clean(field("ALBUM", in: body))
            let rid = clean(field("MUSICRID", in: body)).replacingOccurrences(of: "MUSIC_", with: "")
            guard !rid.isEmpty, !name.isEmpty else { continue }
            let dur = doubleValue(field("DURATION", in: body))
            var cover: String? = nil
            let pic = field("web_albumpic_short", in: body)
            if !pic.isEmpty {
                cover = "https://img4.kuwo.cn/star/albumcover/" + pic
            }
            songs.append(Song(id: "kw-\(rid)",
                              source: .kuwo,
                              sourceID: rid,
                              title: name,
                              artist: artist.isEmpty ? "未知歌手" : artist,
                              album: album,
                              coverURL: cover,
                              duration: dur,
                              locked: false,
                              directURL: nil,
                              license: nil))
        }
        return songs
    }

    private static func field(_ name: String, in body: String) -> String {
        let pattern = "'" + name + "':'((?:\\\\.|[^'\\\\])*)'"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return "" }
        let ns = body as NSString
        let range = NSRange(location: 0, length: ns.length)
        guard let m = regex.firstMatch(in: body, options: [], range: range), m.numberOfRanges >= 2 else { return "" }
        return ns.substring(with: m.range(at: 1))
    }

    private static func clean(_ s: String) -> String {
        var r = s
        r = r.replacingOccurrences(of: "&nbsp;", with: " ")
        r = r.replacingOccurrences(of: "\\\\u0026", with: "&")
        r = r.replacingOccurrences(of: "\\u0026", with: "&")
        r = r.replacingOccurrences(of: "\\'", with: "'")
        r = r.replacingOccurrences(of: "\\/", with: "/")
        r = r.replacingOccurrences(of: "\\\\", with: "")
        r = r.replacingOccurrences(of: "\\\\", with: "")
        return r.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
