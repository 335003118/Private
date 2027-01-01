import Foundation

/// 一行歌词
struct LyricLine: Identifiable, Hashable {
    let id: Int
    let time: Double
    let text: String
}

/// 解析 LRC 歌词
enum LyricParser {
    static func parse(_ raw: String) -> [LyricLine] {
        var pairs: [(Double, String)] = []
        let lines = raw.components(separatedBy: .newlines)
        for line in lines {
            var times: [Double] = []
            var text = line
            while text.hasPrefix("[") {
                guard let close = text.firstIndex(of: "]") else { break }
                let tag = String(text[text.index(after: text.startIndex)..<close])
                if let t = parseTag(tag) { times.append(t) }
                text = String(text[text.index(after: close)...])
            }
            let trimmed = text.trimmingCharacters(in: .whitespaces)
            for t in times {
                pairs.append((t, trimmed))
            }
        }
        pairs.sort { $0.0 < $1.0 }
        var out: [LyricLine] = []
        for (i, p) in pairs.enumerated() {
            out.append(LyricLine(id: i, time: p.0, text: p.1))
        }
        return out
    }

    private static func parseTag(_ tag: String) -> Double? {
        let parts = tag.components(separatedBy: ":")
        guard parts.count == 2, let m = Double(parts[0]), let s = Double(parts[1]) else { return nil }
        return m * 60 + s
    }
}
