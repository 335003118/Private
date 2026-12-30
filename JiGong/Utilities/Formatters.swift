import Foundation

/// 把输入框里的文字转成数字，兼容中文逗号、全角句号
func parseNumber(_ text: String) -> Double {
    let cleaned = text
        .trimmingCharacters(in: .whitespacesAndNewlines)
        .replacingOccurrences(of: ",", with: ".")
        .replacingOccurrences(of: "。", with: ".")
    return Double(cleaned) ?? 0
}

/// 数字与日期的显示格式
enum Fmt {
    /// 金额：不带千分位，最多两位小数，例如 5520.6 / 169 / 12.35
    static func money(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if abs(rounded - rounded.rounded()) < 0.0001 {
            return String(format: "%.0f", rounded)
        }
        if abs(rounded * 10 - (rounded * 10).rounded()) < 0.0001 {
            return String(format: "%.1f", rounded)
        }
        return String(format: "%.2f", rounded)
    }

    /// 金额：固定两位小数，例如 169.00
    static func money2(_ value: Double) -> String {
        String(format: "%.2f", value)
    }

    /// 纯数字（不带千分位），导出 CSV 时用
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

    /// 工数 / 小时：1 / 27.4 / 0.25
    static func days(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if abs(rounded - rounded.rounded()) < 0.0001 {
            return String(format: "%.0f", rounded)
        }
        if abs(rounded * 10 - (rounded * 10).rounded()) < 0.0001 {
            return String(format: "%.1f", rounded)
        }
        return String(format: "%.2f", rounded)
    }

    static func hours(_ value: Double) -> String { days(value) }

    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f
    }()

    private static let editorDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日"
        return f
    }()

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "EEE"
        return f
    }()

    private static let shortDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()

    private static let syncTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 HH:mm"
        return f
    }()

    static func monthTitle(_ date: Date) -> String { monthFormatter.string(from: date) }

    static func weekdayShort(_ date: Date) -> String { weekdayFormatter.string(from: date) }

    static func shortDay(_ date: Date) -> String { shortDayFormatter.string(from: date) }

    static func syncTime(_ date: Date) -> String { syncTimeFormatter.string(from: date) }

    static func dayNumber(_ date: Date) -> String { "\(Calendar.current.component(.day, from: date))" }

    /// 编辑页日期文案：2026年12月30日 · 今天 / 周二
    static func editorDate(_ date: Date) -> String {
        let base = editorDateFormatter.string(from: date)
        if Calendar.current.isDateInToday(date) {
            return "\(base) · 今天"
        }
        if Calendar.current.isDateInYesterday(date) {
            return "\(base) · 昨天"
        }
        return "\(base) · \(weekdayFormatter.string(from: date))"
    }
}
