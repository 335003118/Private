import SwiftUI

private struct MonthStat: Identifiable {
    let month: Int
    var amount: Double = 0
    var workDays: Double = 0
    var overtimeHours: Double = 0
    var count: Int = 0

    init(month: Int) {
        self.month = month
    }

    var id: Int { month }
}

/// 统计页：按年汇总工钱、上班个工、加班小时，并逐月列出每月工钱/个工/加班
struct StatsView: View {
    @EnvironmentObject var store: WorkStore

    @State private var year: Int = Calendar.current.component(.year, from: Date())
    @State private var editorContext: EditorContext?
    @AppStorage("statsHideMoney") private var hideMoney: Bool = false

    private let calendar = Calendar.current

    private var currentYear: Int {
        calendar.component(.year, from: Date())
    }

    private var project: WorkProject { store.currentProject }

    private var yearRecords: [WorkRecord] {
        store.records(projectID: project.id, inYear: year)
    }

    private var yearFinances: [FinanceRecord] {
        store.finances(projectID: project.id, inYear: year)
    }

    private var yearAmount: Double { store.totalAmount(yearRecords) }
    private var yearWorkDays: Double { store.totalWorkDays(yearRecords) }
    private var yearOvertime: Double { store.totalOvertimeHours(yearRecords) }
    private var yearQuantityCount: Int { store.quantityCount(yearRecords) }

    /// 1~12 月每月的工钱、个工、加班小时
    private var monthlyStats: [MonthStat] {
        var rows = (1...12).map { MonthStat(month: $0) }
        for record in yearRecords {
            let month = calendar.component(.month, from: record.date)
            guard month >= 1, month <= 12 else { continue }
            let index = month - 1
            rows[index].amount += record.amount
            rows[index].workDays += record.workDays(standardHours: store.settings.standardHours)
            rows[index].overtimeHours += record.overtimeHours
            rows[index].count += 1
        }
        return rows
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                SummaryCard(
                    title: "\(year)年工钱(元)",
                    amount: yearAmount,
                    workDays: yearWorkDays,
                    overtimeHours: yearOvertime,
                    quantityCount: yearQuantityCount,
                    hidden: $hideMoney
                )
                monthlyStatsCard
                financeCard
                detailSection
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(Theme.background.ignoresSafeArea())
        .fullScreenCover(item: $editorContext) { context in
            RecordEditorView(context: context)
                .environmentObject(store)
        }
    }

    // MARK: - 顶栏

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("统计")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                Menu {
                    ForEach(store.settings.projects) { p in
                        Button {
                            store.selectProject(p.id)
                        } label: {
                            if p.id == project.id {
                                Label(p.name, systemImage: "checkmark")
                            } else {
                                Text(p.name)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text(project.name)
                            .font(.system(size: 13))
                            .foregroundColor(Theme.textSecondary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(Theme.textSecondary)
                    }
                }
                .buttonStyle(.plain)
            }
            Spacer()
            HStack(spacing: 6) {
                Button {
                    year -= 1
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.textSecondary)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Color.white))
                        .overlay(Circle().stroke(Theme.separator, lineWidth: 0.7))
                }
                .buttonStyle(.plain)

                Text("\(year)年")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                    .frame(minWidth: 60)

                Button {
                    if year < currentYear { year += 1 }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(year < currentYear ? Theme.textSecondary : Theme.textTertiary.opacity(0.5))
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(Color.white))
                        .overlay(Circle().stroke(Theme.separator, lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .disabled(year >= currentYear)
            }
        }
    }

    // MARK: - 每月统计表（工钱 / 个工 / 加班）

    private var monthlyStatsCard: some View {
        let stats = monthlyStats
        let currentMonth = calendar.component(.month, from: Date())

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("每月统计")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                Text("全年 \(yearRecords.count) 笔")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textSecondary)
            }

            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    Text("月份")
                        .frame(width: 40, alignment: .leading)
                    Text("工钱(元)")
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    Text("个工")
                        .frame(width: 48, alignment: .trailing)
                    Text("加班(时)")
                        .frame(width: 56, alignment: .trailing)
                }
                .font(.system(size: 11))
                .foregroundColor(Theme.textSecondary)
                .padding(.horizontal, 6)
                .padding(.bottom, 7)

                Divider().background(Theme.separator)

                ForEach(stats) { row in
                    let isCurrent = (year == currentYear && row.month == currentMonth)
                    HStack(spacing: 4) {
                        Text("\(row.month)月")
                            .font(.system(size: 13, weight: isCurrent ? .bold : .medium))
                            .foregroundColor(isCurrent ? Theme.blue : (row.count > 0 ? Theme.textPrimary : Theme.textSecondary))
                            .frame(width: 40, alignment: .leading)

                        Text("¥\(Fmt.money(row.amount))")
                            .font(.system(size: 14, weight: row.count > 0 ? .semibold : .regular, design: .rounded))
                            .foregroundColor(row.count > 0 ? Theme.textPrimary : Theme.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, alignment: .trailing)

                        Text(Fmt.days(row.workDays))
                            .font(.system(size: 13, weight: row.workDays > 0 ? .semibold : .regular, design: .rounded))
                            .foregroundColor(row.workDays > 0 ? Theme.blue : Theme.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(width: 48, alignment: .trailing)

                        Text(Fmt.hours(row.overtimeHours))
                            .font(.system(size: 13, weight: row.overtimeHours > 0 ? .semibold : .regular, design: .rounded))
                            .foregroundColor(row.overtimeHours > 0 ? Theme.orange : Theme.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .frame(width: 56, alignment: .trailing)
                    }
                    .padding(.horizontal, 6)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(isCurrent ? Theme.blueLight.opacity(0.9) : Color.clear)
                    )

                    if row.month != 12 {
                        Divider()
                            .background(Theme.separator.opacity(0.6))
                            .padding(.leading, 6)
                    }
                }
            }
        }
        .panel(padding: 14)
    }

    // MARK: - 借支 / 结算

    private var financeCard: some View {
        let loan = store.totalFinance(yearFinances, kind: .loan)
        let settle = store.totalFinance(yearFinances, kind: .settle)
        return VStack(alignment: .leading, spacing: 10) {
            Text("\(year)年借支 / 结算")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Theme.textPrimary)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("借支合计")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                    Text("¥\(Fmt.money(loan))")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.orange)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.orange.opacity(0.08)))

                VStack(alignment: .leading, spacing: 4) {
                    Text("结算合计")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                    Text("¥\(Fmt.money(settle))")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.green)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.green.opacity(0.08)))
            }
            Text("借支：向老板预支的钱；结算：老板已经结给你的工钱")
                .font(.system(size: 11))
                .foregroundColor(Theme.textTertiary)
        }
        .panel(padding: 14)
    }

    // MARK: - 明细

    @ViewBuilder
    private var detailSection: some View {
        HStack {
            Text("工钱明细")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Theme.textPrimary)
            Spacer()
            Text("\(yearRecords.count) 笔")
                .font(.system(size: 12))
                .foregroundColor(Theme.textSecondary)
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)

        if yearRecords.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 28))
                    .foregroundColor(Theme.blueSoft)
                Text("\(year)年还没有记工记录")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Theme.textPrimary)
                Text("点底部中间的蓝色＋开始记第一笔")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 30)
            .panel(padding: 14)
        } else {
            VStack(spacing: 8) {
                ForEach(yearRecords) { record in
                    Button {
                        editorContext = EditorContext(record: record, mode: .work, date: record.date, projectID: record.projectID)
                    } label: {
                        HStack(spacing: 10) {
                            VStack(spacing: 1) {
                                Text("\(calendar.component(.month, from: record.date))月")
                                    .font(.system(size: 10))
                                    .foregroundColor(Theme.textTertiary)
                                Text("\(calendar.component(.day, from: record.date))")
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundColor(Theme.textPrimary)
                            }
                            .frame(width: 34)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 5) {
                                    Text(record.kind.title)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(Theme.textPrimary)
                                    if record.isRest {
                                        Text("休息")
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundColor(Theme.green)
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 1)
                                            .background(RoundedRectangle(cornerRadius: 3).fill(Theme.green.opacity(0.12)))
                                    }
                                    if !record.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                        Text("备")
                                            .font(.system(size: 9, weight: .bold))
                                            .foregroundColor(.white)
                                            .frame(width: 14, height: 14)
                                            .background(RoundedRectangle(cornerRadius: 3).fill(Theme.orange))
                                    }
                                }
                                Text(record.detailText)
                                    .font(.system(size: 12))
                                    .foregroundColor(Theme.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            Text("¥\(Fmt.money(record.amount))")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundColor(Theme.textPrimary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Theme.separator.opacity(0.75), lineWidth: 0.6)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
