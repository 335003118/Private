import SwiftUI

/// 日期选择弹窗：记新账时支持多选几天；修改时单选
struct DateSelectSheet: View {
    @Environment(\.dismiss) private var dismiss

    let allowsMulti: Bool
    let initialDates: Set<Date>
    let onDone: (Set<Date>) -> Void

    @State private var monthAnchor: Date
    @State private var selection: Set<Date>

    private let calendar = Calendar.current
    private let weekdays = ["一", "二", "三", "四", "五", "六", "日"]

    private var todayStart: Date { calendar.startOfDay(for: Date()) }

    private var canGoNextMonth: Bool {
        calendar.monthStart(for: monthAnchor) < calendar.monthStart(for: Date())
    }

    init(allowsMulti: Bool, initialDates: Set<Date>, onDone: @escaping (Set<Date>) -> Void) {
        self.allowsMulti = allowsMulti
        self.initialDates = initialDates
        self.onDone = onDone
        let normalized = Set(initialDates.map { Calendar.current.startOfDay(for: $0) })
        _selection = State(initialValue: normalized)
        let anchor = normalized.sorted().first ?? Date()
        _monthAnchor = State(initialValue: Calendar.current.monthStart(for: anchor))
    }

    private var cells: [Date?] {
        let start = calendar.monthStart(for: monthAnchor)
        let weekday = calendar.component(.weekday, from: start)
        let leading = (weekday + 5) % 7
        let range = calendar.range(of: .day, in: .month, for: start) ?? 1..<31
        var result: [Date?] = Array(repeating: nil, count: leading)
        for day in range {
            if let d = calendar.date(byAdding: .day, value: day - 1, to: start) {
                result.append(calendar.startOfDay(for: d))
            }
        }
        while result.count % 7 != 0 {
            result.append(nil)
        }
        return result
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                HStack {
                    Button {
                        shiftMonth(-1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.textSecondary)
                            .frame(width: 44, height: 40)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Text(Fmt.monthTitle(monthAnchor))
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(Theme.textPrimary)
                    Spacer()
                    Button {
                        shiftMonth(1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.textSecondary)
                            .frame(width: 44, height: 40)
                    }
                    .buttonStyle(.plain)
                    .disabled(!canGoNextMonth)
                    .opacity(canGoNextMonth ? 1 : 0.3)
                }
                .padding(.horizontal, 14)

                HStack(spacing: 4) {
                    ForEach(weekdays, id: \.self) { w in
                        Text(w)
                            .font(.system(size: 12))
                            .foregroundColor(Theme.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, 14)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 8) {
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, date in
                        if let date = date {
                            dayButton(date)
                        } else {
                            Color.clear.frame(height: 44)
                        }
                    }
                }
                .padding(.horizontal, 14)

                if allowsMulti {
                    Text("已选 \(selection.count) 天，保存时会每天各记一笔")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.textSecondary)
                        .padding(.top, 2)
                } else {
                    Text("当前选择：\(Fmt.editorDate(selection.sorted().first ?? Date()))")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.textSecondary)
                        .padding(.top, 2)
                }

                Text("未来日期不能提前记工")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textTertiary)

                Spacer(minLength: 0)
            }
            .padding(.top, 10)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(allowsMulti ? "选择日期（可多选）" : "选择日期")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundColor(Theme.textSecondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("确定") {
                        var final = selection.filter { calendar.startOfDay(for: $0) <= todayStart }
                        if final.isEmpty {
                            final = Set(initialDates.map { calendar.startOfDay(for: $0) }).filter { $0 <= todayStart }
                        }
                        if final.isEmpty { final = [todayStart] }
                        onDone(final)
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.blue)
                }
            }
        }
        .presentationDetents([.height(430), .large])
    }

    private func dayButton(_ date: Date) -> some View {
        let selected = selection.contains(date)
        let today = calendar.isDateInToday(date)
        let future = calendar.startOfDay(for: date) > todayStart
        return Button {
            guard !future else { return }
            if allowsMulti {
                if selection.contains(date) {
                    if selection.count > 1 { selection.remove(date) }
                } else {
                    selection.insert(date)
                }
            } else {
                selection = [date]
            }
        } label: {
            VStack(spacing: 2) {
                Text("\(calendar.component(.day, from: date))")
                    .font(.system(size: 16, weight: selected ? .bold : .regular, design: .rounded))
                    .foregroundColor(selected ? .white : Theme.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(selected ? Theme.blue : Color.clear))
                    .overlay(
                        Circle()
                            .stroke(today && !selected ? Theme.blue : Color.clear, lineWidth: 1)
                    )
                Text(LunarCalendar.text(for: date))
                    .font(.system(size: 9))
                    .foregroundColor(selected ? Theme.blue : Theme.textTertiary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .opacity(future ? 0.35 : 1)
        }
        .buttonStyle(.plain)
        .disabled(future)
    }

    private func shiftMonth(_ delta: Int) {
        if let d = calendar.date(byAdding: .month, value: delta, to: monthAnchor) {
            monthAnchor = calendar.monthStart(for: d)
        }
    }
}
