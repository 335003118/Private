import Foundation

extension Calendar {
    /// 某天所在月份的 1 号 00:00
    func monthStart(for date: Date) -> Date {
        let comps = dateComponents([.year, .month], from: date)
        return self.date(from: comps) ?? date
    }

    /// 某天所在月份的最后一天 00:00
    func monthEnd(for date: Date) -> Date {
        let start = monthStart(for: date)
        let next = self.date(byAdding: .month, value: 1, to: start) ?? start
        return self.date(byAdding: .day, value: -1, to: next) ?? next
    }

    /// 两个日期是否在同一年同一月
    func isSameMonth(_ lhs: Date, _ rhs: Date) -> Bool {
        let a = dateComponents([.year, .month], from: lhs)
        let b = dateComponents([.year, .month], from: rhs)
        return a.year == b.year && a.month == b.month
    }
}
