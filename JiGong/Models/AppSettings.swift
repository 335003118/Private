import Foundation

/// 计薪设置
struct AppSettings: Codable, Equatable {
    /// 默认日薪（元/天）
    var dailyWage: Double
    /// 每日标准工时（小时）
    var standardHours: Double
    /// 加班时薪（元/小时）
    var overtimeRate: Double

    init(dailyWage: Double = 300, standardHours: Double = 8, overtimeRate: Double = 56.25) {
        self.dailyWage = dailyWage
        self.standardHours = standardHours
        self.overtimeRate = overtimeRate
    }

    enum CodingKeys: String, CodingKey {
        case dailyWage
        case standardHours
        case overtimeRate
    }

    /// 兼容旧版本数据：缺字段时使用默认值
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = AppSettings()
        self.dailyWage = try container.decodeIfPresent(Double.self, forKey: .dailyWage) ?? fallback.dailyWage
        self.standardHours = try container.decodeIfPresent(Double.self, forKey: .standardHours) ?? fallback.standardHours
        self.overtimeRate = try container.decodeIfPresent(Double.self, forKey: .overtimeRate) ?? fallback.overtimeRate
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(dailyWage, forKey: .dailyWage)
        try container.encode(standardHours, forKey: .standardHours)
        try container.encode(overtimeRate, forKey: .overtimeRate)
    }
}
