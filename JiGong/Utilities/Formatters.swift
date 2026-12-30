import Foundation

/// 数字与日期的显示格式
enum Fmt {
    /// 金额：带千分位，最多两位小数，例如 12,345.5
    static func money(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = ","
        formatter.groupingSize = 3
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
    }

    /// 纯数字（不带千分位），导出 CSV 时用，避免逗号拆列
    static func plain(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if abs(rounded - rounded.rounded()) < 0.0001 {
            return String(format: "%.0f", rounded)
        }
        return String(format: "%.2f", rounded)
    }

    /// 月历格子里用的精简金额：300 / 300.5 / 1.2万
    static func shortMoney(_ value: Double) -> String {
        if value >= 10000 {
            let w = value / 10000
            let text = String(format: "%.1f", w)
            if text.hasSuffix(".0") {
                return String(text.dropLast(2)) + "万"
            }
            return text + "万"
        }
        if abs(value - value.rounded()) < 0.005 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.1f", value)
    }

    /// 工时：8 / 7.5 / 7.25
    static func hours(_ value: Double) -> String {
        if abs(value - value.rounded()) < 0.001 {
            return String(format: "%.0f", value)
        }
        if abs(value * 10 - (value * 10).rounded()) < 0.001 {
            return String(format: "%.1f", value)
        }
        return String(format: "%.2f", value)
    }

    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f
    }()

    private static let fullDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f
    }()

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "EEE"
        return f
    }()

    private static let syncTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 HH:mm"
        return f
    }()

    static func monthTitle(_ date: Date) -> String { monthFormatter.string(from: date) }
    static func fullDayTitle(_ date: Date) -> String { fullDayFormatter.string(from: date) }
    static func weekdayShort(_ date: Date) -> String { weekdayFormatter.string(from: date) }
    static func syncTime(_ date: Date) -> String { syncTimeFormatter.string(from: date) }
    static func dayNumber(_ date: Date) -> String { "\(Calendar.current.component(.day, from: date))" }
}
