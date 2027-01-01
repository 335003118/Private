import Foundation

/// 榜单 / 歌单 / 专题 列表入口
struct PlaylistInfo: Identifiable, Hashable {
    enum Kind: String, Hashable {
        case chart      // 网易云排行榜
        case recommend  // 网易云推荐歌单
        case ccmixter   // ccMixter 最新上传
    }

    var id: String
    var source: MusicSource
    var remoteID: String
    var title: String
    var subtitle: String
    var coverURL: String?
    var kind: Kind
}

extension PlaylistInfo {
    /// ccMixter 最新上传（发现页「查看全部」用）
    static let ccLatest = PlaylistInfo(id: "cc-latest",
                                       source: .ccmixter,
                                       remoteID: "latest",
                                       title: "ccMixter 最新上传",
                                       subtitle: "CC 授权 · 可免费收听",
                                       coverURL: nil,
                                       kind: .ccmixter)
}
