import Foundation
import SwiftUI

/// 数据仓库：记录 / 项目 / 借支结算 / 设置，本地持久化、云备份与导出
final class WorkStore: ObservableObject {
    @Published private(set) var records: [WorkRecord] = []
    @Published private(set) var finances: [FinanceRecord] = []
    @Published private(set) var settings: AppSettings = AppSettings()
    @Published private(set) var syncConfig: SyncConfig = SyncConfig()
    @Published private(set) var isSyncing: Bool = false
    @Published var syncMessage: String = ""

    private let calendar = Calendar.current
    private let folderURL: URL
    private let fileURL: URL
    private let syncFileURL: URL
    private let photosFolderURL: URL
    private var autoUploadTask: Task<Void, Never>?

    // MARK: - 存储格式

    struct PersistedData: Codable {
        var records: [WorkRecord]
        var finances: [FinanceRecord]
        var settings: AppSettings
    }

    /// v1.1 旧版数据（从旧版升级时迁移用）
    private struct LegacyWorkRecord: Codable {
        var id: UUID?
        var date: Date
        var hours: Double
        var overtimeHours: Double
        var dailyWage: Double
        var note: String?
    }

    private struct LegacySettings: Codable {
        var dailyWage: Double
        var standardHours: Double
        var overtimeRate: Double
    }

    private struct LegacyPersistedData: Codable {
        var records: [LegacyWorkRecord]
        var settings: LegacySettings
    }

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let folder = base.appendingPathComponent("JiGong", isDirectory: true)
        folderURL = folder
        fileURL = folder.appendingPathComponent("data.json")
        syncFileURL = folder.appendingPathComponent("sync.json")
        photosFolderURL = folder.appendingPathComponent("Photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: photosFolderURL, withIntermediateDirectories: true)
        load()
        loadSyncConfig()
    }

    // MARK: - 读取 / 保存

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        if let saved = try? JSONDecoder().decode(PersistedData.self, from: data) {
            apply(saved)
        } else if let legacy = try? JSONDecoder().decode(LegacyPersistedData.self, from: data) {
            apply(convertLegacy(legacy))
            persist()
        }
    }

    private func apply(_ saved: PersistedData) {
        records = saved.records.sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
        finances = saved.finances.sorted { $0.date > $1.date }
        settings = saved.settings
    }

    private func convertLegacy(_ legacy: LegacyPersistedData) -> PersistedData {
        let project = WorkProject(
            name: "首个记工项目",
            dayWage: legacy.settings.dailyWage,
            overtimeRate: legacy.settings.overtimeRate
        )
        let standard = max(legacy.settings.standardHours, 1)
        let converted: [WorkRecord] = legacy.records.map { old in
            var r = WorkRecord(date: old.date, projectID: project.id)
            r.id = old.id ?? UUID()
            r.kind = .point
            r.days = old.hours / standard
            r.overtimeHours = old.overtimeHours
            r.dayWage = old.dailyWage
            r.overtimeRate = legacy.settings.overtimeRate
            r.note = old.note ?? ""
            r.isRest = old.hours <= 0.0001 && old.overtimeHours <= 0.0001
            r = r.recalculated(standardHours: standard)
            return r
        }
        let newSettings = AppSettings(projects: [project], currentProjectID: project.id, standardHours: standard)
        return PersistedData(records: converted, finances: [], settings: newSettings)
    }

    private func decodePayload(_ data: Data) -> PersistedData? {
        if let saved = try? JSONDecoder().decode(PersistedData.self, from: data) {
            return saved
        }
        if let legacy = try? JSONDecoder().decode(LegacyPersistedData.self, from: data) {
            return convertLegacy(legacy)
        }
        return nil
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let payload = PersistedData(records: records, finances: finances, settings: settings)
        if let data = try? encoder.encode(payload) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: - 记录

    func addRecord(_ record: WorkRecord) {
        addRecords([record], upload: true)
    }

    func addRecords(_ list: [WorkRecord], upload: Bool = true) {
        for item in list {
            var r = item
            r.date = calendar.startOfDay(for: r.date)
            r = r.recalculated(standardHours: settings.standardHours)
            records.append(r)
        }
        sortRecords()
        persist()
        if upload { autoUploadIfNeeded() }
    }

    func updateRecord(_ record: WorkRecord) {
        var r = record
        r.date = calendar.startOfDay(for: r.date)
        r = r.recalculated(standardHours: settings.standardHours)
        guard let index = records.firstIndex(where: { $0.id == r.id }) else { return }
        records[index] = r
        sortRecords()
        persist()
        autoUploadIfNeeded()
    }

    func deleteRecord(_ record: WorkRecord) {
        deletePhotoFiles(record.photos)
        records.removeAll { $0.id == record.id }
        persist()
        autoUploadIfNeeded()
    }

    private func sortRecords() {
        records.sort { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }
    }

    // MARK: - 借支 / 结算

    func addFinance(_ item: FinanceRecord) {
        var f = item
        f.date = calendar.startOfDay(for: f.date)
        finances.append(f)
        sortFinances()
        persist()
        autoUploadIfNeeded()
    }

    func updateFinance(_ item: FinanceRecord) {
        var f = item
        f.date = calendar.startOfDay(for: f.date)
        guard let index = finances.firstIndex(where: { $0.id == f.id }) else { return }
        finances[index] = f
        sortFinances()
        persist()
        autoUploadIfNeeded()
    }

    func deleteFinance(_ item: FinanceRecord) {
        finances.removeAll { $0.id == item.id }
        persist()
        autoUploadIfNeeded()
    }

    private func sortFinances() {
        finances.sort { $0.date > $1.date }
    }

    // MARK: - 项目

    var currentProject: WorkProject { settings.currentProject }

    func selectProject(_ id: UUID) {
        guard settings.projects.contains(where: { $0.id == id }) else { return }
        settings.currentProjectID = id
        persist()
    }

    func addProject(_ project: WorkProject) {
        var p = project
        if p.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { p.name = "新项目" }
        settings.projects.append(p)
        settings.currentProjectID = p.id
        persist()
        autoUploadIfNeeded()
    }

    func updateProject(_ project: WorkProject) {
        guard let index = settings.projects.firstIndex(where: { $0.id == project.id }) else { return }
        settings.projects[index] = project
        persist()
        autoUploadIfNeeded()
    }

    /// 删除项目会同时删掉它名下的记录和借支/结算（至少保留一个项目）
    func deleteProject(_ project: WorkProject) {
        guard settings.projects.count > 1 else { return }
        let owned = records.filter { $0.projectID == project.id }
        for r in owned { deletePhotoFiles(r.photos) }
        records.removeAll { $0.projectID == project.id }
        finances.removeAll { $0.projectID == project.id }
        settings.projects.removeAll { $0.id == project.id }
        if settings.currentProjectID == project.id, let first = settings.projects.first {
            settings.currentProjectID = first.id
        }
        persist()
        autoUploadIfNeeded()
    }

    func updateStandardHours(_ hours: Double) {
        settings.standardHours = max(1, min(24, hours))
        persist()
        autoUploadIfNeeded()
    }

    // MARK: - 查询

    func records(on day: Date, projectID: UUID? = nil) -> [WorkRecord] {
        let target = calendar.startOfDay(for: day)
        return records.filter {
            calendar.isDate($0.date, inSameDayAs: target) && (projectID == nil || $0.projectID == projectID)
        }
    }

    func finances(on day: Date, projectID: UUID? = nil) -> [FinanceRecord] {
        let target = calendar.startOfDay(for: day)
        return finances.filter {
            calendar.isDate($0.date, inSameDayAs: target) && (projectID == nil || $0.projectID == projectID)
        }
    }

    func records(projectID: UUID, inMonthOf date: Date) -> [WorkRecord] {
        records.filter { $0.projectID == projectID && calendar.isSameMonth($0.date, date) }
    }

    func records(projectID: UUID, inYear year: Int) -> [WorkRecord] {
        records.filter { $0.projectID == projectID && calendar.component(.year, from: $0.date) == year }
    }

    func finances(projectID: UUID, inMonthOf date: Date) -> [FinanceRecord] {
        finances.filter { $0.projectID == projectID && calendar.isSameMonth($0.date, date) }
    }

    func finances(projectID: UUID, inYear year: Int) -> [FinanceRecord] {
        finances.filter { $0.projectID == projectID && calendar.component(.year, from: $0.date) == year }
    }

    // MARK: - 汇总

    func totalAmount(_ list: [WorkRecord]) -> Double {
        list.reduce(0) { $0 + $1.amount }
    }

    /// 上班合计（个工）：只算点工、不含休息
    func totalWorkDays(_ list: [WorkRecord]) -> Double {
        list.reduce(0) { $0 + $1.workDays(standardHours: settings.standardHours) }
    }

    func totalOvertimeHours(_ list: [WorkRecord]) -> Double {
        list.reduce(0) { $0 + $1.overtimeHours }
    }

    /// 工量笔数
    func quantityCount(_ list: [WorkRecord]) -> Int {
        list.filter { $0.kind == .quantity }.count
    }

    func totalFinance(_ list: [FinanceRecord], kind: FinanceKind) -> Double {
        list.filter { $0.kind == kind }.reduce(0) { $0 + $1.amount }
    }

    // MARK: - 照片

    func photoURL(_ name: String) -> URL {
        photosFolderURL.appendingPathComponent(name)
    }

    /// 把照片数据存到本机，返回文件名
    func savePhoto(_ data: Data) -> String? {
        let name = UUID().uuidString + ".jpg"
        do {
            try data.write(to: photoURL(name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    func deletePhotoFiles(_ names: [String]) {
        for name in names {
            try? FileManager.default.removeItem(at: photoURL(name))
        }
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

    /// 数据变动后延迟 1.5 秒自动上传（多次连续修改只传最后一次）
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

    /// 把本机全部数据上传到坚果云（不包含账号密码）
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
        let payload = PersistedData(records: records, finances: finances, settings: settings)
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
                return "上传成功：\(records.count) 条记工已保存到坚果云"
            }
            if http.statusCode == 401 { return "上传失败：坚果云账号或应用密码不对（401）" }
            if http.statusCode == 403 { return "上传失败：坚果云拒绝访问（403），请确认填的是应用密码" }
            if http.statusCode == 409 { return "上传失败：云端目录不存在或冲突（409），请检查文件地址" }
            return "上传失败：服务器返回 \(http.statusCode)"
        } catch {
            return "上传失败：\(error.localizedDescription)"
        }
    }

    /// 从坚果云拉取备份，覆盖本机全部数据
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
            guard let saved = decodePayload(data) else {
                return "恢复失败：云端文件不是有效的记工备份"
            }
            apply(saved)
            persist()
            syncConfig.lastSyncAt = Date()
            persistSyncConfig()
            return "恢复成功：已从云端恢复 \(records.count) 条记工"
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

    /// 生成 CSV 文件（Excel / WPS 可直接打开）
    func csvFileURL() -> URL? {
        let sorted = records.sorted { $0.date > $1.date }

        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.locale = Locale(identifier: "zh_CN")
        weekdayFormatter.dateFormat = "EEEE"

        var lines: [String] = ["日期,星期,项目,类型,上班(个工),上班(小时),上下午,加班(小时),包工金额,数量,单位,单价,工钱,备注"]
        for record in sorted {
            let note = record.note
                .replacingOccurrences(of: ",", with: "，")
                .replacingOccurrences(of: "\n", with: " ")
            let projectName = settings.projectName(record.projectID)
            var workDaysText = ""
            var workHoursText = ""
            var dayPartText = ""
            var overtimeText = ""
            var lumpText = ""
            var quantityText = ""
            var unitText = ""
            var priceText = ""
            switch record.kind {
            case .point:
                workDaysText = Fmt.plain(record.workDays(standardHours: settings.standardHours))
                workHoursText = record.byHour ? Fmt.plain(record.workHours) : ""
                dayPartText = record.dayPart.rawValue
                overtimeText = Fmt.plain(record.overtimeHours)
            case .lump:
                lumpText = Fmt.plain(record.lumpAmount)
            case .quantity:
                quantityText = Fmt.plain(record.quantity)
                unitText = record.unitName.replacingOccurrences(of: ",", with: "，")
                priceText = Fmt.plain(record.unitPrice)
            }
            let fields: [String] = [
                dateFormatter.string(from: record.date),
                weekdayFormatter.string(from: record.date),
                projectName.replacingOccurrences(of: ",", with: "，"),
                record.kind.title,
                workDaysText,
                workHoursText,
                dayPartText,
                overtimeText,
                lumpText,
                quantityText,
                unitText,
                priceText,
                Fmt.plain(record.amount),
                note
            ]
            lines.append(fields.joined(separator: ","))
        }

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

    /// 生成完整备份文件（记工 + 借支结算 + 项目设置）
    func backupFileURL() -> URL? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let payload = PersistedData(records: records, finances: finances, settings: settings)
        guard let data = try? encoder.encode(payload) else { return nil }
        let url = exportFolder().appendingPathComponent("记工备份.json")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    func canRestore(_ data: Data) -> Bool {
        decodePayload(data) != nil
    }

    /// 从备份数据恢复，成功返回恢复的记工条数，失败返回 nil
    func restore(from data: Data) -> Int? {
        guard let saved = decodePayload(data) else { return nil }
        apply(saved)
        persist()
        autoUploadIfNeeded()
        return records.count
    }

    /// 清空全部记录（保留项目与设置）
    func eraseAllRecords() {
        for r in records { deletePhotoFiles(r.photos) }
        records = []
        finances = []
        persist()
        autoUploadIfNeeded()
    }
}
