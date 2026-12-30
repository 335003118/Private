import SwiftUI

struct DaySheetItem: Identifiable {
    let id = UUID()
    let date: Date
}

/// 月历里某一天的汇总
struct DaySummary {
    var workDays: Double = 0
    var overtimeHours: Double = 0
    var restCount: Int = 0
    var lumpCount: Int = 0
    var quantityCount: Int = 0
    var totalAmount: Double = 0
    var quantityText: String = ""
    var hasNote: Bool = false
    var recordCount: Int = 0
}

struct HomeView: View {
    @EnvironmentObject var store: WorkStore
    let onOpenSettings: () -> Void

    @State private var monthAnchor: Date = Date()
    @State private var daySheet: DaySheetItem?
    @State private var editorContext: EditorContext?
    @State private var showFutureAlert: Bool = false
    @AppStorage("homeHideMoney") private var hideMoney: Bool = false

    private let calendar = Calendar.current
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    private var project: WorkProject { store.currentProject }

    private var monthRecords: [WorkRecord] {
        store.records(projectID: project.id, inMonthOf: monthAnchor)
    }

    private var monthSummary: DaySummary {
        var s = DaySummary()
        for r in monthRecords {
            s.totalAmount += r.amount
            s.recordCount += 1
            switch r.kind {
            case .point:
                if r.isRest {
                    s.restCount += 1
                } else {
                    s.workDays += r.workDays(standardHours: store.settings.standardHours)
                    s.overtimeHours += r.overtimeHours
                }
            case .lump:
                s.lumpCount += 1
            case .quantity:
                s.quantityCount += 1
            }
            if !r.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                s.hasNote = true
            }
        }
        return s
    }

    /// 按“几号”汇总当月记录
    private var summariesByDay: [Int: DaySummary] {
        var dict: [Int: DaySummary] = [:]
        for r in monthRecords {
            let day = calendar.component(.day, from: r.date)
            var s = dict[day] ?? DaySummary()
            s.totalAmount += r.amount
            s.recordCount += 1
            switch r.kind {
            case .point:
                if r.isRest {
                    s.restCount += 1
                } else {
                    s.workDays += r.workDays(standardHours: store.settings.standardHours)
                    s.overtimeHours += r.overtimeHours
                }
            case .lump:
                s.lumpCount += 1
            case .quantity:
                s.quantityCount += 1
                if s.quantityText.isEmpty {
                    s.quantityText = "\(Fmt.days(r.quantity))\(r.unitName)"
                }
            }
            if !r.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                s.hasNote = true
            }
            dict[day] = s
        }
        return dict
    }

    /// 月历格子：月初前面补 nil，后面补齐 7 的倍数
    private var calendarCells: [Date?] {
        let start = calendar.monthStart(for: monthAnchor)
        let weekday = calendar.component(.weekday, from: start) // 1=周日 ... 7=周六
        let leading = (weekday + 5) % 7 // 周一为一周第一天
        let range = calendar.range(of: .day, in: .month, for: start) ?? 1..<31
        var cells: [Date?] = Array(repeating: nil, count: leading)
        for day in range {
            if let d = calendar.date(byAdding: .day, value: day - 1, to: start) {
                cells.append(d)
            }
        }
        while cells.count % 7 != 0 {
            cells.append(nil)
        }
        return cells
    }

    private var canGoNextMonth: Bool {
        calendar.monthStart(for: monthAnchor) < calendar.monthStart(for: Date())
    }

    private var isCurrentMonth: Bool {
        calendar.isSameMonth(monthAnchor, Date())
    }

    private var shareText: String {
        let title = Fmt.monthTitle(monthAnchor)
        let s = monthSummary
        return "【\(project.name)】\(title)工钱 \(Fmt.money(s.totalAmount)) 元｜上班 \(Fmt.days(s.workDays)) 个工｜加班 \(Fmt.hours(s.overtimeHours)) 小时｜工量 \(s.quantityCount) 笔"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                topBar
                projectRow
                    .padding(.top, 8)
                SummaryCard(
                    title: "本月工钱(元)",
                    amount: monthSummary.totalAmount,
                    workDays: monthSummary.workDays,
                    overtimeHours: monthSummary.overtimeHours,
                    quantityCount: monthSummary.quantityCount,
                    hidden: $hideMoney
                )
                .padding(.top, 14)

                weekdayHeader
                    .padding(.top, 16)
                calendarGrid
                    .padding(.top, 6)
                Text("点空白日期直接记工，点已有记录的日期看明细（未来日期不能提前记）")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background.ignoresSafeArea())
        .sheet(item: $daySheet) { item in
            DayDetailView(date: item.date, projectID: project.id)
                .environmentObject(store)
        }
        .fullScreenCover(item: $editorContext) { context in
            RecordEditorView(context: context)
                .environmentObject(store)
        }
        .alert("时间未到", isPresented: $showFutureAlert) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("还没到这一天，不能提前记工。")
        }
    }

    // MARK: - 顶栏

    private var topBar: some View {
        HStack(spacing: 0) {
            Button {
                shiftMonth(-1)
            } label: {
                Text("上个月")
                    .font(.system(size: 15))
                    .foregroundColor(Theme.textSecondary)
            }
            .buttonStyle(.plain)

            Button {
                if !isCurrentMonth {
                    monthAnchor = calendar.monthStart(for: Date())
                }
            } label: {
                VStack(spacing: 1) {
                    Text(Fmt.monthTitle(monthAnchor))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Theme.textPrimary)
                    Text(isCurrentMonth ? "本月" : "点回本月")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(Theme.blue)
                }
                .frame(minWidth: 118)
                .padding(.horizontal, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                shiftMonth(1)
            } label: {
                Text("下个月")
                    .font(.system(size: 15))
                    .foregroundColor(Theme.textSecondary)
            }
            .buttonStyle(.plain)
            .disabled(!canGoNextMonth)
            .opacity(canGoNextMonth ? 1 : 0.38)

            Spacer(minLength: 4)

            ShareLink(item: shareText) {
                VStack(spacing: 2) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 17, weight: .medium))
                    Text("分享")
                        .font(.system(size: 10))
                }
                .foregroundColor(Theme.textSecondary)
                .frame(width: 40, height: 42)
            }
        }
        .padding(.top, 6)
        .padding(.horizontal, 2)
    }

    private var projectRow: some View {
        HStack {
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
                HStack(spacing: 4) {
                    Text(project.name)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Theme.textSecondary)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: onOpenSettings) {
                HStack(spacing: 4) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 11, weight: .medium))
                    Text("设置")
                        .font(.system(size: 13))
                }
                .foregroundColor(Theme.textPrimary)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(Capsule().fill(Color.white))
                .overlay(Capsule().stroke(Theme.separator, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 2)
    }

    // MARK: - 星期与月历

    private var weekdayHeader: some View {
        HStack(spacing: 4) {
            ForEach(weekdays, id: \.self) { w in
                Text(w)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 0)
    }

    private var calendarGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        let cells = calendarCells
        let summaries = summariesByDay
        return LazyVGrid(columns: columns, spacing: 4) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                if let date = date {
                    dayCell(date: date, summary: summaries[calendar.component(.day, from: date)])
                } else {
                    Color.clear
                        .frame(height: 72)
                }
            }
        }
    }

    private func dayCell(date: Date, summary: DaySummary?) -> some View {
        let today = calendar.isDateInToday(date)
        let todayStart = calendar.startOfDay(for: Date())
        let future = calendar.startOfDay(for: date) > todayStart
        let selected = daySheet != nil && calendar.isDate(daySheet!.date, inSameDayAs: date)
        let hasAny = (summary?.recordCount ?? 0) > 0
        let bg: Color = (today || selected) ? Theme.blueLight : Color.white
        let stroke: Color = selected ? Theme.blue : (today ? Theme.blueSoft.opacity(0.7) : (hasAny ? Theme.borderBlue : Theme.borderBlue.opacity(0.55)))
        let lineWidth: CGFloat = selected ? 1.4 : 1

        return Button {
            handleTap(date)
        } label: {
            VStack(spacing: 0) {
                Text(today ? "今" : "\(calendar.component(.day, from: date))")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundColor(future ? Theme.textTertiary : (today ? Theme.blue : Theme.textPrimary))
                    .frame(height: 24)
                Text(LunarCalendar.text(for: date))
                    .font(.system(size: 10))
                    .foregroundColor(Theme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(height: 14)

                Spacer(minLength: 1)

                if let summary = summary, summary.recordCount > 0 {
                    if let primary = primaryLine(summary) {
                        Text(primary.text)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(primary.color)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(height: 16)
                    }
                    if let secondary = secondaryLine(summary) {
                        Text(secondary.text)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(secondary.color)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(height: 16)
                    }
                }
            }
            .padding(.top, 5)
            .padding(.bottom, 5)
            .frame(maxWidth: .infinity)
            .frame(height: 72)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(bg)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(stroke, lineWidth: lineWidth)
            )
            .overlay(alignment: .topTrailing) {
                if summary?.hasNote == true {
                    Text("备")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 14, height: 14)
                        .background(RoundedRectangle(cornerRadius: 3).fill(Theme.orange))
                        .padding(.top, 3)
                        .padding(.trailing, 3)
                }
            }
            .opacity(future ? 0.45 : 1)
        }
        .buttonStyle(.plain)
    }

    private func primaryLine(_ s: DaySummary) -> (text: String, color: Color)? {
        if s.workDays > 0 {
            return ("\(Fmt.days(s.workDays))工", Theme.textPrimary)
        }
        if s.lumpCount > 0 {
            return ("包工", Theme.textPrimary)
        }
        if s.quantityCount > 0 {
            return (s.quantityText.isEmpty ? "工量" : s.quantityText, Theme.textPrimary)
        }
        if s.restCount > 0 {
            return ("休", Theme.green)
        }
        return nil
    }

    private func secondaryLine(_ s: DaySummary) -> (text: String, color: Color)? {
        if s.overtimeHours > 0 {
            return ("\(Fmt.hours(s.overtimeHours))时", Theme.blue)
        }
        if s.lumpCount > 0 || s.quantityCount > 0 {
            if s.totalAmount > 0 {
                return ("¥\(Fmt.shortMoney(s.totalAmount))", Theme.blue)
            }
        }
        return nil
    }

    private func handleTap(_ date: Date) {
        let today = calendar.startOfDay(for: Date())
        if calendar.startOfDay(for: date) > today {
            showFutureAlert = true
            return
        }
        let dayRecords = store.records(on: date, projectID: project.id)
        let dayFinances = store.finances(on: date, projectID: project.id)
        if dayRecords.isEmpty && dayFinances.isEmpty {
            // 空白日期：不再经过“当日明细”中转，直接进记工页，填好点保存即可
            editorContext = EditorContext(mode: .work, date: date, projectID: project.id)
        } else {
            daySheet = DaySheetItem(date: date)
        }
    }

    private func shiftMonth(_ delta: Int) {
        if let d = calendar.date(byAdding: .month, value: delta, to: monthAnchor) {
            monthAnchor = calendar.monthStart(for: d)
        }
    }
}
