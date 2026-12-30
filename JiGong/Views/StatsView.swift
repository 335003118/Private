import SwiftUI
import Foundation

/// 某个月的统计结果
struct MonthStat: Identifiable {
    let id: Int
    let month: Int
    let wage: Double
    let days: Int
    let hours: Double
    let overtime: Double
}

struct StatsView: View {
    @EnvironmentObject private var store: WorkStore

    @State private var year: Int = Calendar.current.component(.year, from: Date())

    private var calendar: Calendar { Calendar.current }

    private var yearRecords: [WorkRecord] {
        store.recordsInYear(year)
    }

    private var stats: [MonthStat] {
        let cal = Calendar.current
        let list = yearRecords
        var result: [MonthStat] = []
        for month in 1...12 {
            let monthList = list.filter { cal.component(.month, from: $0.date) == month }
            result.append(
                MonthStat(
                    id: month,
                    month: month,
                    wage: store.totalWage(monthList),
                    days: store.workDays(monthList),
                    hours: store.totalHours(monthList),
                    overtime: store.totalOvertime(monthList)
                )
            )
        }
        return result
    }

    private var maxWage: Double {
        stats.map { $0.wage }.max() ?? 0
    }

    private var activeMonths: [MonthStat] {
        let filtered = stats.filter { $0.wage > 0 || $0.days > 0 }
        return Array(filtered.reversed())
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    header
                    SummaryCard(
                        title: "\(year)年 全年工资",
                        wage: store.totalWage(yearRecords),
                        days: store.workDays(yearRecords),
                        hours: store.totalHours(yearRecords),
                        overtime: store.totalOvertime(yearRecords)
                    )
                    chartCard
                    monthListCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 40)
            }
        }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("统计")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.textPrimary)
                Text("看看每个月挣了多少")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textSecondary)
            }
            Spacer()
            HStack(spacing: 10) {
                yearArrow(systemName: "chevron.left") {
                    year -= 1
                }

                Text("\(year)年")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.textPrimary)

                yearArrow(systemName: "chevron.right") {
                    year += 1
                }
            }
        }
        .padding(.top, 6)
    }

    private func yearArrow(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Theme.textPrimary)
                .frame(width: 34, height: 34)
                .background(Theme.card, in: Circle())
                .overlay(
                    Circle()
                        .stroke(Theme.separator.opacity(0.6), lineWidth: 0.5)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 柱状图

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("月工资走势")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.textPrimary)

            HStack(alignment: .bottom, spacing: 5) {
                ForEach(stats) { stat in
                    VStack(spacing: 5) {
                        Spacer(minLength: 0)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(barColor(for: stat))
                            .frame(height: barHeight(for: stat))
                        Text("\(stat.month)")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundColor(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 150)
        }
        .card(padding: 16, cornerRadius: 20)
    }

    private func barHeight(for stat: MonthStat) -> CGFloat {
        guard maxWage > 0 else { return 2 }
        if stat.wage <= 0 { return 2 }
        let ratio = CGFloat(stat.wage / maxWage)
        return max(6, ratio * 118)
    }

    private func barColor(for stat: MonthStat) -> Color {
        if stat.wage <= 0 { return Theme.separator }
        let currentMonth = calendar.component(.month, from: Date())
        let currentYear = calendar.component(.year, from: Date())
        if stat.month == currentMonth && year == currentYear {
            return Theme.accent
        }
        return Theme.accent.opacity(0.45)
    }

    // MARK: - 月度明细

    private var monthListCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("月度明细")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.textPrimary)

            if activeMonths.isEmpty {
                Text("这一年还没有记工记录")
                    .font(.system(size: 14))
                    .foregroundColor(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                ForEach(activeMonths) { stat in
                    HStack(spacing: 12) {
                        Text("\(stat.month)月")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.accent)
                            .frame(width: 42, height: 32)
                            .background(Theme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("出工 \(stat.days) 天 · 工时 \(Fmt.hours(stat.hours))h")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(Theme.textPrimary)
                            if stat.overtime > 0 {
                                Text("加班 \(Fmt.hours(stat.overtime)) 小时")
                                    .font(.system(size: 11))
                                    .foregroundColor(Theme.textSecondary)
                            }
                        }

                        Spacer(minLength: 6)

                        Text("¥\(Fmt.money(stat.wage))")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundColor(Theme.green)
                            .lineLimit(1)
                    }

                    if stat.id != activeMonths.last?.id {
                        Rectangle()
                            .fill(Theme.separator.opacity(0.7))
                            .frame(height: 0.6)
                    }
                }
            }
        }
        .card(padding: 16, cornerRadius: 20)
    }
}
