import Foundation
import SwiftUI

/// 数据仓库：负责记录的增删改查、汇总统计、本地持久化与导出备份
final class WorkStore: ObservableObject {
    @Published private(set) var records: [WorkRecord] = []
    @Published private(set) var settings: AppSettings = AppSettings()
    @Published private(set) var syncConfig: SyncConfig = SyncConfig()
    @Published private(set) var isSyncing: Bool = false
    @Published var syncMessage: String = ""

    private let calendar = Calendar.current
    private let fileURL: URL
    private let syncFileURL: URL
    private var autoUploadTask: Task<Void, Never>?

    private struct PersistedData: Codable {
        var records: [WorkRecord]
        var settings: AppSettings
    }

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folder = base.appendingPathComponent("JiGong", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        fileURL = folder.appendingPathComponent("data.json")
        syncFileURL = folder.appendingPathComponent("sync.json")
        load()
        loadSyncConfig()
    }

    // MARK: - 读取 / 保存

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let saved = try? JSONDecoder().decode(PersistedData.self, from: data) else {
            return
        }
        records = saved.records.sorted { $0.date > $1.date }
        settings = saved.settings
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let payload = PersistedData(records: records, settings: settings)
        if let data = try? encoder.encode(payload) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: - 记录的新增 / 修改 / 删除

    func add(_ record: WorkRecord) {
        var item = record
        item.date = calendar.startOfDay(for: item.date)
        records.append(item)
        sortRecords()
        persist()
        autoUploadIfNeeded()
    }

    func update(_ record: WorkRecord) {
        var item = record
        item.date = calendar.startOfDay(for: item.date)
        guard let index = records.firstIndex(where: { $0.id == item.id }) else { return }
        records[index] = item
        sortRecords()
        persist()
        autoUploadIfNeeded()
    }

    func delete(_ record: WorkRecord) {
        records.removeAll { $0.id == record.id }
        persist()
        autoUploadIfNeeded()
    }

    func eraseAll() {
        records = []
        persist()
        autoUploadIfNeeded()
    }

    private func sortRecords() {
        records.sort { $0.date > $1.date }
    }

    // MARK: - 查询

    func recordsOn(_ day: Date) -> [WorkRecord] {
        let target = calendar.startOfDay(for: day)
        return records.filter { calendar.isDate($0.date, inSameDayAs: target) }
    }

    func recordsInMonth(of date: Date) -> [WorkRecord] {
        records.filter { calendar.isSameMonth($0.date, date) }
    }

    func recordsInYear(_ year: Int) -> [WorkRecord] {
        records.filter { calendar.component(.year, from: $0.date) == year }
    }

    // MARK: - 汇总

    /// 单条记录的工资
    func wage(of record: WorkRecord) -> Double {
        record.wage(settings: settings)
    }

    func totalWage(_ list: [WorkRecord]) -> Double {
        list.reduce(0) { $0 + $1.wage(settings: settings) }
    }

    func totalHours(_ list: [WorkRecord]) -> Double {
        list.reduce(0) { $0 + $1.hours }
    }

    func totalOvertime(_ list: [WorkRecord]) -> Double {
        list.reduce(0) { $0 + $1.overtimeHours }
    }

    /// 出工天数：同一天记多笔只算一天
    func workDays(_ list: [WorkRecord]) -> Int {
        Set(list.map { calendar.startOfDay(for: $0.date) }).count
    }

    // MARK: - 设置

    func updateSettings(_ newSettings: AppSettings) {
        settings = newSettings
        persist()
        autoUploadIfNeeded()
    }

    // MARK: - 云备份（坚果云 WebDAV）

    private func loadSyncConfig() {
        guard let data = try? Data(contentsOf: syncFileURL),
              let saved = try? JSONDecoder().decode(SyncConfig.self, from: data) else {
            return
        }
        syncConfig = saved
    }

    private func persistSyncConfig() {
        if let data = try? JSONEncoder().encode(syncConfig) {
            try? data.write(to: syncFileURL, options: .atomic)
        }
    }

    func updateSyncConfig(_ newConfig: SyncConfig) {
        syncConfig = newConfig
        persistSyncConfig()
        autoUploadIfNeeded()
    }

    /// 记工变动后延迟 1.5 秒自动上传（多次连续修改只传最后一次）
    private func autoUploadIfNeeded() {
        autoUploadTask?.cancel()
        guard syncConfig.enabled, syncConfig.autoUpload, syncConfig.isReady else { return }
        autoUploadTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if Task.isCancelled { return }
            guard let self = self else { return }
            let result = await self.syncUpload()
            self.syncMessage = result
        }
    }

    private func validatedSyncURL() -> URL? {
        let trimmed = syncConfig.serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return nil
        }
        return url
    }

    private func basicAuthToken() -> String {
        let account = syncConfig.username.trimmingCharacters(in: .whitespacesAndNewlines)
        let login = "\(account):\(syncConfig.appPassword)"
        return Data(login.utf8).base64EncodedString()
    }

    /// 把本机全部记录 + 计薪设置上传到坚果云（不包含账号密码）
    @MainActor
    func syncUpload() async -> String {
        if isSyncing { return "正在同步中，请稍候" }
        guard let url = validatedSyncURL() else {
            return "上传失败：云备份地址格式不对，应为 https:// 开头"
        }
        guard syncConfig.isReady else {
            return "上传失败：请先填写坚果云账号和应用密码"
        }

        isSyncing = true
        defer { isSyncing = false }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let payload = PersistedData(records: records, settings: settings)
        guard let body = try? encoder.encode(payload) else {
            return "上传失败：数据打包出错"
        }

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.timeoutInterval = 25
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Basic \(basicAuthToken())", forHTTPHeaderField: "Authorization")
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = body

        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return "上传失败：云端没有返回有效响应"
            }
            if (200...299).contains(http.statusCode) {
                syncConfig.lastSyncAt = Date()
                persistSyncConfig()
                return "上传成功：\(records.count) 条记录已保存到坚果云"
            }
            if http.statusCode == 401 { return "上传失败：坚果云账号或应用密码不对（401）" }
            if http.statusCode == 403 { return "上传失败：坚果云拒绝访问（403），请确认填的是应用密码" }
            if http.statusCode == 409 { return "上传失败：云端目录不存在或冲突（409），请检查文件地址" }
            return "上传失败：服务器返回 \(http.statusCode)"
        } catch {
            return "上传失败：\(error.localizedDescription)"
        }
    }

    /// 从坚果云拉取备份，覆盖本机记录和计薪设置
    @MainActor
    func syncDownload() async -> String {
        if isSyncing { return "正在同步中，请稍候" }
        guard let url = validatedSyncURL() else {
            return "恢复失败：云备份地址格式不对，应为 https:// 开头"
        }
        guard syncConfig.isReady else {
            return "恢复失败：请先填写坚果云账号和应用密码"
        }

        isSyncing = true
        defer { isSyncing = false }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 25
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Basic \(basicAuthToken())", forHTTPHeaderField: "Authorization")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return "恢复失败：云端没有返回有效响应"
            }
            if http.statusCode == 404 { return "恢复失败：云端还没有备份文件，请先点「立即上传到云端」" }
            if http.statusCode == 401 { return "恢复失败：坚果云账号或应用密码不对（401）" }
            guard (200...299).contains(http.statusCode) else {
                return "恢复失败：服务器返回 \(http.statusCode)"
            }
            guard let saved = try? JSONDecoder().decode(PersistedData.self, from: data) else {
                return "恢复失败：云端文件不是有效的记工备份"
            }
            records = saved.records.sorted { $0.date > $1.date }
            settings = saved.settings
            persist()
            syncConfig.lastSyncAt = Date()
            persistSyncConfig()
            return "恢复成功：已从云端恢复 \(records.count) 条记录"
        } catch {
            return "恢复失败：\(error.localizedDescription)"
        }
    }

    // MARK: - 导出 / 备份 / 恢复

    private func exportFolder() -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("JiGongExport", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 生成 CSV 文件（Excel / WPS 可直接打开），返回文件地址
    func csvFileURL() -> URL? {
        let sorted = records.sorted { $0.date > $1.date }

        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.locale = Locale(identifier: "zh_CN")
        weekdayFormatter.dateFormat = "EEEE"

        var lines: [String] = ["日期,星期,正常工时,加班工时,日薪,加班时薪,当天工资,备注"]
        for record in sorted {
            let note = record.note
                .replacingOccurrences(of: ",", with: "，")
                .replacingOccurrences(of: "\n", with: " ")
            let fields: [String] = [
                dateFormatter.string(from: record.date),
                weekdayFormatter.string(from: record.date),
                Fmt.plain(record.hours),
                Fmt.plain(record.overtimeHours),
                Fmt.plain(record.dailyWage),
                Fmt.plain(settings.overtimeRate),
                Fmt.plain(record.wage(settings: settings)),
                note
            ]
            lines.append(fields.joined(separator: ","))
        }

        // 开头加 BOM，Excel 打开中文不乱码
        let csv = "\u{FEFF}" + lines.joined(separator: "\n")
        let url = exportFolder().appendingPathComponent("记工明细.csv")
        guard let data = csv.data(using: .utf8) else { return nil }
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// 生成完整备份文件（全部记录 + 设置），返回文件地址
    func backupFileURL() -> URL? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let payload = PersistedData(records: records, settings: settings)
        guard let data = try? encoder.encode(payload) else { return nil }
        let url = exportFolder().appendingPathComponent("记工备份.json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// 检查一份数据是否是有效的备份文件
    func canRestore(_ data: Data) -> Bool {
        (try? JSONDecoder().decode(PersistedData.self, from: data)) != nil
    }

    /// 从备份数据恢复，成功返回恢复的记录条数，失败返回 nil
    func restore(from data: Data) -> Int? {
        guard let saved = try? JSONDecoder().decode(PersistedData.self, from: data) else {
            return nil
        }
        records = saved.records.sorted { $0.date > $1.date }
        settings = saved.settings
        persist()
        autoUploadIfNeeded()
        return records.count
    }
}
