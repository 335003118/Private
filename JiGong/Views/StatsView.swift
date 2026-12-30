import SwiftUI

/// 统计页：按年汇总工钱、上班个工、加班小时，带 12 个月柱状图和明细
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

    private var monthlyAmounts: [Double] {
        (1...12).map { month in
            guard let date = monthDate(month) else { return 0 }
            return store.totalAmount(store.records(projectID: project.id, inMonthOf: date))
        }
    }

    private func monthDate(_ month: Int) -> Date? {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = 1
        return calendar.date(from: comps)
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
                chartCard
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

    // MARK: - 柱状图

    private var chartCard: some View {
        let amounts = monthlyAmounts
        let maxValue = max(amounts.max() ?? 0, 1)
        let currentMonth = calendar.component(.month, from: Date())

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("每月工钱（元）")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                Text("最高 \(Fmt.money(amounts.max() ?? 0))")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textSecondary)
            }

            HStack(alignment: .bottom, spacing: 4) {
                ForEach(1...12, id: \.self) { month in
                    let value = amounts[month - 1]
                    let isCurrent = (year == currentYear && month == currentMonth)
                    VStack(spacing: 3) {
                        Spacer(minLength: 0)
                        Text(value > 0 ? Fmt.shortMoney(value) : "")
                            .font(.system(size: 8))
                            .foregroundColor(Theme.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(isCurrent ? Theme.blueDeep : (value > 0 ? Theme.blueSoft : Theme.chip))
                            .frame(height: value > 0 ? max(4, CGFloat(value / maxValue) * 78) : 3)
                        Text("\(month)")
                            .font(.system(size: 10, weight: isCurrent ? .bold : .regular))
                            .foregroundColor(isCurrent ? Theme.blue : Theme.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 112, alignment: .bottom)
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
