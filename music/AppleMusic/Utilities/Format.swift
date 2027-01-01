import Foundation

enum Format {
    /// 秒 → "m:ss"
    static func time(_ seconds: Double) -> String {
        if !seconds.isFinite || seconds < 0 { return "0:00" }
        let s = Int(seconds.rounded())
        return String(format: "%ld:%02ld", s / 60, s % 60)
    }

    /// 播放量等大数字 → "1.2万" / "1.0亿"
    static func count(_ n: Int) -> String {
        if n >= 100_000_000 {
            return String(format: "%.1f亿", Double(n) / 100_000_000)
        }
        if n >= 10_000 {
            return String(format: "%.1f万", Double(n) / 10_000)
        }
        return "\(n)"
    }
}
