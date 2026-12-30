import Foundation

/// 云备份设置（只保存在本机 sync.json，不会上传到云端）
struct SyncConfig: Codable, Equatable {
    /// 是否启用云备份
    var enabled: Bool = false
    /// 记工变动后是否自动上传
    var autoUpload: Bool = true
    /// 坚果云 WebDAV 文件地址
    var serverURL: String = "https://dav.jianguoyun.com/dav/jigong-backup.json"
    /// 坚果云账号（邮箱）
    var username: String = ""
    /// 坚果云应用密码（不是登录密码）
    var appPassword: String = ""
    /// 上次上传 / 恢复成功的时间
    var lastSyncAt: Date?

    /// 地址、账号、应用密码是否已填完整
    var isReady: Bool {
        let trimmedURL = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmedURL),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return false
        }
        let account = username.trimmingCharacters(in: .whitespacesAndNewlines)
        return !account.isEmpty && !appPassword.isEmpty
    }
}
