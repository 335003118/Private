import Foundation

/// 全局设置：项目列表、当前项目、标准工时
struct AppSettings: Codable, Equatable {
    var projects: [WorkProject]
    var currentProjectID: UUID
    /// 每天标准工时（选小时折算个工、加班选工天时用到）
    var standardHours: Double

    init() {
        let first = WorkProject(name: "首个记工项目", dayWage: 169, overtimeRate: 17)
        self.projects = [first]
        self.currentProjectID = first.id
        self.standardHours = 8
    }

    init(projects: [WorkProject], currentProjectID: UUID, standardHours: Double = 8) {
        self.projects = projects
        self.currentProjectID = currentProjectID
        self.standardHours = standardHours
    }

    enum CodingKeys: String, CodingKey {
        case projects
        case currentProjectID
        case standardHours
    }

    /// 兼容缺字段的情况
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = AppSettings()
        let savedProjects = try c.decodeIfPresent([WorkProject].self, forKey: .projects) ?? []
        self.projects = savedProjects.isEmpty ? fallback.projects : savedProjects
        let savedID = try c.decodeIfPresent(UUID.self, forKey: .currentProjectID)
        if let savedID = savedID, self.projects.contains(where: { $0.id == savedID }) {
            self.currentProjectID = savedID
        } else {
            self.currentProjectID = self.projects[0].id
        }
        let hours = try c.decodeIfPresent(Double.self, forKey: .standardHours) ?? 8
        self.standardHours = max(hours, 1)
    }

    /// 当前项目（找不到时退回第一个）
    var currentProject: WorkProject {
        projects.first(where: { $0.id == currentProjectID }) ?? projects.first ?? WorkProject(name: "首个记工项目")
    }

    func project(_ id: UUID) -> WorkProject? {
        projects.first(where: { $0.id == id })
    }

    func projectName(_ id: UUID) -> String {
        project(id)?.name ?? "未命名项目"
    }
}
