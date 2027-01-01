import Foundation

/// 音乐来源
enum MusicSource: String, Codable, CaseIterable, Identifiable, Hashable {
    case netease
    case kuwo
    case ccmixter

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .netease: return "网易云"
        case .kuwo: return "酷我"
        case .ccmixter: return "ccMixter"
        }
    }

    var tagline: String {
        switch self {
        case .netease: return "公开免费曲目"
        case .kuwo: return "公开免费曲目"
        case .ccmixter: return "CC 授权音乐"
        }
    }
}

/// 一首歌（跨音源通用模型）
struct Song: Identifiable, Codable, Hashable {
    var id: String              // 全局唯一：ne-123 / kw-456 / cc-789
    var source: MusicSource
    var sourceID: String        // 音源内部的 id
    var title: String
    var artist: String
    var album: String
    var coverURL: String?
    var duration: Double        // 秒
    var locked: Bool            // true = VIP / 付费专辑，公开接口播不了
    var directURL: String?      // ccMixter 这类直接给 mp3 地址的
    var license: String?        // CC 授权协议名
}
