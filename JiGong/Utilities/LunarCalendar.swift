import Foundation

/// 农历日期 & 节日简称（日历格子里的小字，例如 廿三、冬月）
enum LunarCalendar {
    private static let chinese = Calendar(identifier: .chinese)

    private static let dayNames: [String] = [
        "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
        "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
        "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"
    ]

    private static let monthNames: [String] = [
        "正月", "二月", "三月", "四月", "五月", "六月",
        "七月", "八月", "九月", "十月", "冬月", "腊月"
    ]

    private static let festivals: [String: String] = [
        "01-01": "元旦",
        "05-01": "劳动",
        "10-01": "国庆",
        "12-24": "平安",
        "12-25": "圣诞"
    ]

    private static let festivalFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MM-dd"
        return f
    }()

    static func text(for date: Date) -> String {
        let key = festivalFormatter.string(from: date)
        if let festival = festivals[key] {
            return festival
        }
        let comps = chinese.dateComponents([.day, .month], from: date)
        guard let day = comps.day, day >= 1 else { return "" }
        if day == 1 {
            let month = comps.month ?? 1
            let index = max(0, min(monthNames.count - 1, month - 1))
            return monthNames[index]
        }
        let index = min(dayNames.count - 1, day - 1)
        return dayNames[index]
    }
}
