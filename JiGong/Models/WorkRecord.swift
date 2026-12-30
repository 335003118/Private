import Foundation

/// 一条记工记录
struct WorkRecord: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date
    /// 正常工时（小时）
    var hours: Double
    /// 加班工时（小时）
    var overtimeHours: Double
    /// 当天日薪（元/天）
    var dailyWage: Double
    /// 备注
    var note: String = ""

    /// 当天应得工资 = 日薪 ÷ 标准工时 × 正常工时 + 加班时薪 × 加班工时
    func wage(settings: AppSettings) -> Double {
        let standard = max(settings.standardHours, 1)
        let normal = dailyWage * (hours / standard)
        let overtime = settings.overtimeRate * overtimeHours
        return normal + overtime
    }
}
