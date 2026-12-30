import SwiftUI
import Foundation

/// 打开记工编辑页时传入的上下文：record 为 nil 表示新增
struct EditorContext: Identifiable {
    let id = UUID()
    var record: WorkRecord?
    var defaultDate: Date
    var defaultHours: Double
    var defaultDailyWage: Double
}

/// 月历格子数据
struct DayCellItem: Identifiable {
    let id: Int
    let date: Date?
}

struct HomeView: View {
    @EnvironmentObject private var store: WorkStore

    @State private var monthAnchor: Date = Calendar.current.monthStart(for: Date())
    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var editorContext: EditorContext?

    private let calendar = Calendar.current

    // MARK: - 数据

    private var monthRecords: [WorkRecord] {
        store.recordsInMonth(of: monthAnchor)
    }

    private var recordsByDay: [Date: [WorkRecord]] {
        let cal = Calendar.current
        return Dictionary(grouping: monthRecords) { cal.startOfDay(for: $0.date) }
    }

    private var selectedDay: Date {
        calendar.startOfDay(for: selectedDate)
    }

    private var selectedRecords: [WorkRecord] {
        recordsByDay[selectedDay] ?? []
    }

    private var isCurrentMonth: Bool {
        calendar.isSameMonth(monthAnchor, Date())
    }

    /// 把当月排成 7 列（周一到周日）的格子，开头和结尾补空位
    private var cells: [DayCellItem] {
        let start = calendar.monthStart(for: monthAnchor)
        guard let range = calendar.range(of: .day, in: .month, for: start) else { return [] }
        let firstWeekday = calendar.component(.weekday, from: start) // 1 = 周日
        let leading = (firstWeekday + 5) % 7 // 以周一为一周的第一天

        var items: [DayCellItem] = []
        var index = 0
        for _ in 0..<leading {
            items.append(DayCellItem(id: index, date: nil))
            index += 1
        }
        for day in range {
            let date = calendar.date(byAdding: .day, value: day - 1, to: start) ?? start
            items.append(DayCellItem(id: index, date: calendar.startOfDay(for: date)))
            index += 1
        }
        while items.count % 7 != 0 {
            items.append(DayCellItem(id: index, date: nil))
            index += 1
        }
        return items
    }

    // MARK: - 页面

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    header
                    monthSwitcher
                    SummaryCard(
                        title: "\(Fmt.monthTitle(monthAnchor)) 工资",
                        wage: store.totalWage(monthRecords),
                        days: store.workDays(monthRecords),
                        hours: store.totalHours(monthRecords),
                        overtime: store.totalOvertime(monthRecords)
                    )
                    calendarCard
                    selectedDaySection
                    monthDetailSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 96)
            }

            addButton
        }
        .sheet(item: $editorContext) { context in
            RecordEditorView(context: context)
                .environmentObject(store)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                Text("苹果记工")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.textPrimary)
                Text("每一份辛苦，都记得明明白白")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textSecondary)
            }
            Spacer()
            if !isCurrentMonth {
                Button {
                    goToCurrentMonth()
                } label: {
                    Text("回到本月")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Theme.accent.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 6)
    }

    private var monthSwitcher: some View {
        HStack {
            monthArrow(systemName: "chevron.left") {
                moveMonth(-1)
            }

            Spacer()

            Text(Fmt.monthTitle(monthAnchor))
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundColor(Theme.textPrimary)

            Spacer()

            monthArrow(systemName: "chevron.right") {
                moveMonth(1)
            }
        }
    }

    private func monthArrow(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Theme.textPrimary)
                .frame(width: 36, height: 36)
                .background(Theme.card, in: Circle())
                .overlay(
                    Circle()
                        .stroke(Theme.separator.opacity(0.6), lineWidth: 0.5)
                )
        }
        .buttonStyle(.plain)
    }

    private var calendarCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 0) {
                ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { name in
                    Text(name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 6) {
                ForEach(cells) { cell in
                    if let date = cell.date {
                        dayCell(for: date)
                    } else {
                        Color.clear.frame(height: 46)
                    }
                }
            }
        }
        .card(padding: 14, cornerRadius: 22)
    }

    private func dayCell(for date: Date) -> DayCell {
        let key = calendar.startOfDay(for: date)
        let dayRecords = recordsByDay[key] ?? []
        return DayCell(
            date: date,
            amount: store.totalWage(dayRecords),
            hasRecords: !dayRecords.isEmpty,
            isSelected: calendar.isDate(date, inSameDayAs: selectedDay),
            isToday: calendar.isDateInToday(date),
            onTap: {
                selectedDate = key
            }
        )
    }

    private var selectedDaySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(Fmt.fullDayTitle(selectedDay))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                Button {
                    openEditor(for: nil, date: selectedDay)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                        Text("记一笔")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Theme.accent)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 4)

            if selectedRecords.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "tray")
                        .font(.system(size: 16))
                        .foregroundColor(Theme.textSecondary)
                    Text("这一天还没有记工，点右上角“记一笔”")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.textSecondary)
                    Spacer()
                }
                .card(padding: 14, cornerRadius: 16)
            } else {
                ForEach(selectedRecords) { record in
                    row(for: record)
                }
            }
        }
    }

    private var monthDetailSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("本月明细")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                Text("共 \(monthRecords.count) 条")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textSecondary)
            }
            .padding(.horizontal, 4)

            if monthRecords.isEmpty {
                Text("这个月还没有任何记录")
                    .font(.system(size: 14))
                    .foregroundColor(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(padding: 14, cornerRadius: 16)
            } else {
                ForEach(monthRecords) { record in
                    row(for: record)
                }
            }
        }
    }

    private func row(for record: WorkRecord) -> some View {
        RecordRow(
            record: record,
            wage: store.wage(of: record),
            onTap: {
                openEditor(for: record, date: record.date)
            },
            onDelete: {
                store.delete(record)
            }
        )
    }

    private var addButton: some View {
        Button {
            openEditor(for: nil, date: selectedDay)
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 56, height: 56)
                .background(Theme.accent, in: Circle())
                .shadow(color: Theme.accent.opacity(0.35), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(.plain)
        .padding(.trailing, 20)
        .padding(.bottom, 18)
    }

    // MARK: - 操作

    private func openEditor(for record: WorkRecord?, date: Date) {
        editorContext = EditorContext(
            record: record,
            defaultDate: date,
            defaultHours: store.settings.standardHours,
            defaultDailyWage: store.settings.dailyWage
        )
    }

    private func moveMonth(_ offset: Int) {
        guard let moved = calendar.date(byAdding: .month, value: offset, to: monthAnchor) else { return }
        let newAnchor = calendar.monthStart(for: moved)
        monthAnchor = newAnchor
        if calendar.isSameMonth(newAnchor, Date()) {
            selectedDate = calendar.startOfDay(for: Date())
        } else {
            selectedDate = newAnchor
        }
    }

    private func goToCurrentMonth() {
        monthAnchor = calendar.monthStart(for: Date())
        selectedDate = calendar.startOfDay(for: Date())
    }
}

// MARK: - 月历格子

struct DayCell: View {
    let date: Date
    let amount: Double
    let hasRecords: Bool
    let isSelected: Bool
    let isToday: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 1) {
                Text("\(Calendar.current.component(.day, from: date))")
                    .font(.system(size: 15, weight: isSelected || isToday ? .bold : .medium, design: .rounded))
                    .foregroundColor(dayNumberColor)

                if hasRecords {
                    Text("¥\(Fmt.shortMoney(amount))")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .foregroundColor(isSelected ? Color.white.opacity(0.95) : Theme.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                } else {
                    Color.clear.frame(height: 11)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(backgroundColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(isToday && !isSelected ? Theme.accent : Color.clear, lineWidth: 1.2)
            )
        }
        .buttonStyle(.plain)
    }

    private var dayNumberColor: Color {
        if isSelected { return Color.white }
        if hasRecords { return Theme.textPrimary }
        return Theme.textSecondary
    }

    private var backgroundColor: Color {
        if isSelected { return Theme.accent }
        if isToday { return Theme.accent.opacity(0.10) }
        return Color.clear
    }
}
