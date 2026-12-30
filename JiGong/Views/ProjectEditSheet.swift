import SwiftUI

/// 新建 / 修改项目：项目名、上班单价（元/个工）、加班单价（元/小时）
struct ProjectEditSheet: View {
    @Environment(\.dismiss) private var dismiss

    let project: WorkProject
    let isNew: Bool
    let standardHours: Double
    let onSave: (WorkProject) -> Void

    @State private var name: String
    @State private var dayWageText: String
    @State private var overtimeRateText: String
    @State private var quantityUnit: String

    init(project: WorkProject, isNew: Bool, standardHours: Double = 8, onSave: @escaping (WorkProject) -> Void) {
        self.project = project
        self.isNew = isNew
        self.standardHours = standardHours
        self.onSave = onSave
        _name = State(initialValue: isNew ? "" : project.name)
        _dayWageText = State(initialValue: Fmt.money(project.dayWage))
        _overtimeRateText = State(initialValue: Fmt.money(project.effectiveOvertimeRate(standardHours: standardHours)))
        _quantityUnit = State(initialValue: project.quantityUnit)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("例如：首个记工项目", text: $name)
                        .font(.system(size: 16))
                } header: {
                    Text("项目名称")
                }

                Section {
                    HStack {
                        Text("上班")
                            .foregroundColor(Theme.textPrimary)
                        TextField("169", text: $dayWageText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                        Text("元/个工")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.textSecondary)
                    }
                    HStack {
                        Text("加班")
                            .foregroundColor(Theme.textPrimary)
                        TextField("17", text: $overtimeRateText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                        Text("元/小时")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.textSecondary)
                    }
                } header: {
                    Text("工价")
                } footer: {
                    Text("工价只影响以后新记的账，已经记好的记录按当时的单价保留。记工页点「工钱」还能设置标准工时和加班按工天算。")
                }

                Section {
                    TextField("件 / 米 / 平方", text: $quantityUnit)
                        .font(.system(size: 16))
                } header: {
                    Text("工量默认单位")
                }
            }
            .navigationTitle(isNew ? "新建项目" : "项目设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundColor(Theme.textSecondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存") {
                        var p = project
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        p.name = trimmed.isEmpty ? (isNew ? "新记工项目" : project.name) : trimmed
                        p.dayWage = max(0, parseNumber(dayWageText))
                        let newHourRate = max(0, parseNumber(overtimeRateText))
                        let oldHourRate = project.effectiveOvertimeRate(standardHours: standardHours)
                        if isNew || abs(newHourRate - oldHourRate) > 0.0001 {
                            p.overtimeRate = newHourRate
                            p.overtimeByDay = false
                            p.overtimeDayWage = nil
                        }
                        let unit = quantityUnit.trimmingCharacters(in: .whitespacesAndNewlines)
                        p.quantityUnit = unit.isEmpty ? "件" : unit
                        onSave(p)
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.blue)
                }
            }
        }
        .preferredColorScheme(.light)
    }
}
