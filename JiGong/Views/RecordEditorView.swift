import SwiftUI
import Foundation

/// 新增 / 编辑一条记工记录（以 sheet 形式弹出）
struct RecordEditorView: View {
    @EnvironmentObject private var store: WorkStore
    @Environment(\.dismiss) private var dismiss

    let context: EditorContext

    @State private var date: Date
    @State private var hours: Double
    @State private var overtimeHours: Double
    @State private var dailyWage: Double
    @State private var note: String
    @State private var showDeleteDialog = false

    init(context: EditorContext) {
        self.context = context
        let record = context.record
        _date = State(initialValue: record?.date ?? context.defaultDate)
        _hours = State(initialValue: record?.hours ?? context.defaultHours)
        _overtimeHours = State(initialValue: record?.overtimeHours ?? 0)
        _dailyWage = State(initialValue: record?.dailyWage ?? context.defaultDailyWage)
        _note = State(initialValue: record?.note ?? "")
    }

    private var standardHours: Double {
        max(store.settings.standardHours, 1)
    }

    /// 实时预览：当天工资
    private var previewWage: Double {
        let normal = dailyWage * (hours / standardHours)
        let overtime = store.settings.overtimeRate * overtimeHours
        return max(0, normal + overtime)
    }

    private var canSave: Bool {
        (hours + overtimeHours) > 0.0001 && dailyWage >= 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    dateCard
                    hoursCard
                    overtimeCard
                    wageCard
                    noteCard
                    previewCard
                    if context.record != nil {
                        deleteButton
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(context.record == nil ? "记一笔" : "编辑记工")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                    }
                    .bold()
                    .disabled(!canSave)
                }
            }
            .confirmationDialog("确定删除这条记工吗？", isPresented: $showDeleteDialog, titleVisibility: .visible) {
                Button("删除", role: .destructive) {
                    deleteRecord()
                }
                Button("取消", role: .cancel) {
                }
            }
        }
    }

    // MARK: - 各输入卡片

    private var dateCard: some View {
        HStack {
            Label("日期", systemImage: "calendar")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Theme.textPrimary)
            Spacer()
            DatePicker("", selection: $date, displayedComponents: .date)
                .labelsHidden()
                .datePickerStyle(.compact)
                .environment(\.locale, Locale(identifier: "zh_CN"))
        }
        .card(padding: 14, cornerRadius: 16)
    }

    private var hoursCard: some View {
        VStack(spacing: 12) {
            HStack {
                Label("正常工时", systemImage: "clock")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                stepControl(value: $hours, range: 0...24, step: 0.5)
            }
            HStack(spacing: 8) {
                quickHoursButton(title: "半天 \(Fmt.hours(standardHours / 2))h", value: standardHours / 2)
                quickHoursButton(title: "全天 \(Fmt.hours(standardHours))h", value: standardHours)
                quickHoursButton(title: "0", value: 0)
            }
        }
        .card(padding: 14, cornerRadius: 16)
    }

    private var overtimeCard: some View {
        VStack(spacing: 12) {
            HStack {
                Label("加班工时", systemImage: "moon.stars")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                stepControl(value: $overtimeHours, range: 0...16, step: 0.5)
            }
            HStack(spacing: 8) {
                quickHoursButton(title: "不加班", value: 0)
                quickHoursButton(title: "1 小时", value: 1)
                quickHoursButton(title: "2 小时", value: 2)
                quickHoursButton(title: "3 小时", value: 3)
            }
        }
        .card(padding: 14, cornerRadius: 16)
    }

    private var wageCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("当天日薪", systemImage: "yensign.circle")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    Text("¥")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.textSecondary)
                    TextField("0", value: $dailyWage, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.textPrimary)
                        .frame(width: 90)
                    Text("元/天")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                }
            }
            Text("默认取设置里的日薪，可以单独修改这一天")
                .font(.system(size: 11))
                .foregroundColor(Theme.textSecondary)
        }
        .card(padding: 14, cornerRadius: 16)
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("备注", systemImage: "square.and.pencil")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Theme.textPrimary)
            TextField("比如：工地东侧、包工、借支 200……（选填）", text: $note, axis: .vertical)
                .lineLimit(2...4)
                .font(.system(size: 15))
                .foregroundColor(Theme.textPrimary)
                .padding(10)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .card(padding: 14, cornerRadius: 16)
    }

    private var previewCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("当天工资")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Theme.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("¥")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text(Fmt.money(previewWage))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                }
                .foregroundColor(Theme.green)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("日薪 ÷ \(Fmt.hours(standardHours))h × 工时")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textSecondary)
                Text("+ 加班时薪 ¥\(Fmt.money(store.settings.overtimeRate)) × 加班")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .card(padding: 16, cornerRadius: 16)
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            showDeleteDialog = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "trash")
                Text("删除这条记工")
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(Theme.danger)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(Theme.danger.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 小组件

    private func stepControl(value: Binding<Double>, range: ClosedRange<Double>, step: Double) -> some View {
        HStack(spacing: 10) {
            Button {
                value.wrappedValue = max(range.lowerBound, value.wrappedValue - step)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.accent)
                    .frame(width: 34, height: 34)
                    .background(Theme.accent.opacity(0.12), in: Circle())
            }
            .buttonStyle(.plain)

            Text("\(Fmt.hours(value.wrappedValue))h")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundColor(Theme.textPrimary)
                .frame(minWidth: 54)
                .multilineTextAlignment(.center)

            Button {
                value.wrappedValue = min(range.upperBound, value.wrappedValue + step)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(.white)
                    .frame(width: 34, height: 34)
                    .background(Theme.accent, in: Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private func quickHoursButton(title: String, value: Double) -> some View {
        let isOn = abs(hours - value) < 0.001
        return Button {
            hours = value
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(isOn ? Color.white : Theme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isOn ? Theme.accent : Theme.accent.opacity(0.10))
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 保存 / 删除

    private func save() {
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if var existing = context.record {
            existing.date = date
            existing.hours = hours
            existing.overtimeHours = overtimeHours
            existing.dailyWage = dailyWage
            existing.note = trimmedNote
            store.update(existing)
        } else {
            let newRecord = WorkRecord(
                date: date,
                hours: hours,
                overtimeHours: overtimeHours,
                dailyWage: dailyWage,
                note: trimmedNote
            )
            store.add(newRecord)
        }
        dismiss()
    }

    private func deleteRecord() {
        if let existing = context.record {
            store.delete(existing)
        }
        dismiss()
    }
}
