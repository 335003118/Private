import SwiftUI
import PhotosUI
import UIKit

/// 输入数字（选工天 / 选小时 / 加班天数…）的小弹窗
struct NumberPrompt: Identifiable {
    enum Kind {
        case workDays
        case workHours
        case overtimeHours
        case overtimeDays
    }

    let id = UUID()
    let kind: Kind
    let title: String
    let initial: String
    let unitText: String
}

private struct NumberInputSheet: View {
    @Environment(\.dismiss) private var dismiss
    let prompt: NumberPrompt
    let onDone: (Double) -> Void

    @State private var text: String = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text(prompt.title)
                    .font(.system(size: 14))
                    .foregroundColor(Theme.textSecondary)

                VStack(alignment: .leading, spacing: 8) {
                    Text("快捷选择（点一下直接确定）")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                    HStack(spacing: 8) {
                        ForEach(presets, id: \.self) { value in
                            Button {
                                onDone(max(0, value))
                                dismiss()
                            } label: {
                                Text("\(Fmt.days(value))\(prompt.unitText)")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Theme.blue)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.75)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 36)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(Theme.blueLight)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack(spacing: 8) {
                    TextField("0", text: $text)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.textPrimary)
                        .focused($focused)
                    Text(prompt.unitText)
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textSecondary)
                }
                .padding(.horizontal, 14)
                .frame(height: 58)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.chip))

                Text("也可以自己输入小数，例如 0.4 个工、1.5 小时")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textTertiary)

                Spacer(minLength: 0)
            }
            .padding(18)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("输入数字")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundColor(Theme.textSecondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("确定") {
                        let value = max(0, parseNumber(text))
                        onDone(value)
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.blue)
                }
            }
        }
        .presentationDetents([.height(330)])
        .onAppear {
            text = prompt.initial
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                focused = true
            }
        }
    }

    private var presets: [Double] {
        switch prompt.kind {
        case .workDays: return [0.5, 1, 1.5, 2]
        case .workHours: return [4, 6, 8, 10]
        case .overtimeHours: return [1, 2, 3, 4]
        case .overtimeDays: return [0.5, 1, 1.5, 2]
        }
    }
}

/// 手动修改这一笔的工钱金额
private struct AmountEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    let currentAmount: Double
    let autoAmount: Double
    let isOverridden: Bool
    let onDone: (Double) -> Void
    let onReset: () -> Void

    @State private var text: String = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("修改这笔的工钱金额（元）")
                    .font(.system(size: 14))
                    .foregroundColor(Theme.textSecondary)
                HStack(spacing: 8) {
                    Text("¥")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(Theme.blue)
                    TextField("0.00", text: $text)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.blue)
                        .focused($focused)
                    if !text.isEmpty {
                        Button {
                            text = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 17))
                                .foregroundColor(Theme.textTertiary)
                        }
                        .buttonStyle(.plain)
                    }
                    Text("元")
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textSecondary)
                }
                .padding(.horizontal, 14)
                .frame(height: 58)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.chip))

                Text("自动计算金额：¥\(Fmt.money2(autoAmount))")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textTertiary)

                if isOverridden {
                    Button {
                        onReset()
                        dismiss()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 12, weight: .semibold))
                            Text("恢复自动计算（¥\(Fmt.money2(autoAmount))）")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundColor(Theme.blue)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.blueLight))
                    }
                    .buttonStyle(.plain)
                } else {
                    Text("修改后，这一笔按你填的金额记账；以后想改回自动计算，再点工钱这一行即可恢复。")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .padding(18)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("修改金额")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("取消") { dismiss() }
                        .foregroundColor(Theme.textSecondary)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("确定") {
                        onDone(max(0, parseNumber(text)))
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.blue)
                }
            }
        }
        .presentationDetents([.height(330)])
        .onAppear {
            text = Fmt.money2(currentAmount)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                focused = true
            }
        }
    }
}

/// 记工 / 修改记工 / 记借支结算 / 修改借支结算，全都在这一个页面里
struct RecordEditorView: View {
    @EnvironmentObject var store: WorkStore
    @Environment(\.dismiss) private var dismiss

    let context: EditorContext
    private let calendar = Calendar.current

    @State private var mode: EditorMode
    @State private var kind: WorkKind
    @State private var projectID: UUID
    @State private var selectedDates: Set<Date>

    // 点工
    @State private var dayPart: DayPart
    @State private var isRest: Bool
    @State private var byHour: Bool
    @State private var days: Double
    @State private var workHours: Double
    @State private var overtimeHours: Double

    // 包工 / 工量
    @State private var lumpAmountText: String
    @State private var quantityText: String
    @State private var unitPriceText: String
    @State private var unitName: String

    // 备注与照片
    @State private var note: String
    @State private var existingPhotos: [String]
    @State private var removedPhotos: [String] = []
    @State private var newPhotos: [Data] = []

    // 借支 / 结算
    @State private var financeKind: FinanceKind
    @State private var financeAmountText: String

    /// 手动修改后的工钱金额；nil 表示自动计算
    @State private var manualAmount: Double?

    // 弹窗
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var numberPrompt: NumberPrompt?
    @State private var showDateSheet: Bool = false
    @State private var showAmountSheet: Bool = false
    @State private var showDeleteConfirm: Bool = false

    init(context: EditorContext) {
        self.context = context
        let rec = context.record
        let fin = context.finance
        let baseDate = Calendar.current.startOfDay(for: rec?.date ?? fin?.date ?? context.date)

        _mode = State(initialValue: context.mode)
        _kind = State(initialValue: rec?.kind ?? .point)
        _projectID = State(initialValue: rec?.projectID ?? fin?.projectID ?? context.projectID ?? UUID())
        _selectedDates = State(initialValue: [baseDate])

        _dayPart = State(initialValue: rec?.dayPart ?? .full)
        _isRest = State(initialValue: rec?.isRest ?? false)
        _byHour = State(initialValue: rec?.byHour ?? false)
        _days = State(initialValue: rec?.days ?? 1)
        _workHours = State(initialValue: rec?.workHours ?? 0)
        _overtimeHours = State(initialValue: rec?.overtimeHours ?? 0)

        _lumpAmountText = State(initialValue: rec.map { $0.lumpAmount > 0 ? Fmt.money($0.lumpAmount) : "" } ?? "")
        _quantityText = State(initialValue: rec.map { $0.quantity > 0 ? Fmt.days($0.quantity) : "" } ?? "")
        _unitPriceText = State(initialValue: rec.map { $0.unitPrice > 0 ? Fmt.money($0.unitPrice) : "" } ?? "")
        _unitName = State(initialValue: rec?.unitName ?? "件")

        _note = State(initialValue: rec?.note ?? "")
        _existingPhotos = State(initialValue: rec?.photos ?? [])

        _financeKind = State(initialValue: fin?.kind ?? .loan)
        _financeAmountText = State(initialValue: fin.map { $0.amount > 0 ? Fmt.money($0.amount) : "" } ?? "")
        _manualAmount = State(initialValue: rec?.manualAmount)
    }

    // MARK: - 计算属性

    private var project: WorkProject {
        store.settings.project(projectID) ?? store.currentProject
    }

    private var standardHours: Double {
        max(store.settings.standardHours, 1)
    }

    private var isEditing: Bool {
        context.record != nil || context.finance != nil
    }

    private var allowsMultiDate: Bool {
        !isEditing && mode == .work
    }

    private var sortedDates: [Date] {
        selectedDates.sorted()
    }

    private var dateTitle: String {
        if selectedDates.count > 1 {
            return "已选 \(selectedDates.count) 天"
        }
        return Fmt.editorDate(sortedDates.first ?? Date())
    }

    private var editTitle: String {
        if let f = context.finance {
            return "修改\(f.kind.rawValue)"
        }
        if let r = context.record {
            return r.kind.editTitle
        }
        return "记工"
    }

    /// 按上班/加班或包工/工量自动算出的工钱
    private var autoPay: Double {
        switch kind {
        case .point:
            if isRest { return 0 }
            let effectiveDays = byHour ? workHours / standardHours : days
            let pay = effectiveDays * project.dayWage + overtimeHours * project.overtimeRate
            return (pay * 100).rounded() / 100
        case .lump:
            return parseNumber(lumpAmountText)
        case .quantity:
            let pay = parseNumber(quantityText) * parseNumber(unitPriceText)
            return (pay * 100).rounded() / 100
        }
    }

    /// 最终工钱：手动改过就用修改后的金额，否则用自动计算
    private var totalPay: Double {
        if let manual = manualAmount {
            return (max(0, manual) * 100).rounded() / 100
        }
        return autoPay
    }

    private var primaryWorkButtonTitle: String {
        if byHour && !isRest {
            return "\(Fmt.hours(workHours))时"
        }
        return "\(Fmt.days(days))个工"
    }

    // MARK: - 页面

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    if mode == .finance {
                        financeForm
                    } else {
                        workForm
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Theme.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
        .onAppear {
            if store.settings.project(projectID) == nil {
                projectID = store.currentProject.id
            }
            if context.record == nil && context.finance == nil {
                let unit = unitName.trimmingCharacters(in: .whitespacesAndNewlines)
                if unit.isEmpty || unit == "件" {
                    unitName = project.quantityUnit
                }
            }
        }
        .onChange(of: photoPickerItem) { item in
            handlePhoto(item)
        }
        .sheet(item: $numberPrompt) { prompt in
            NumberInputSheet(prompt: prompt) { value in
                applyPrompt(prompt.kind, value: value)
            }
        }
        .sheet(isPresented: $showDateSheet) {
            DateSelectSheet(allowsMulti: allowsMultiDate, initialDates: selectedDates) { newSet in
                selectedDates = newSet
            }
        }
        .sheet(isPresented: $showAmountSheet) {
            AmountEditSheet(
                currentAmount: totalPay,
                autoAmount: autoPay,
                isOverridden: manualAmount != nil,
                onDone: { value in
                    manualAmount = (max(0, value) * 100).rounded() / 100
                },
                onReset: {
                    manualAmount = nil
                }
            )
        }
        .alert("删除这条记录？", isPresented: $showDeleteConfirm) {
            Button("删除", role: .destructive) { deleteCurrent() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后不能恢复")
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { hideKeyboard() }
                    .foregroundColor(Theme.blue)
            }
        }
        .preferredColorScheme(.light)
    }

    // MARK: - 顶栏

    private var topBar: some View {
        HStack(spacing: 0) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(Theme.textPrimary)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            if isEditing {
                Text(editTitle)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
            } else {
                HStack(spacing: 22) {
                    topTabButton("记工", selected: mode == .work) {
                        switchMode(.work)
                    }
                    topTabButton("记借支/结算", selected: mode == .finance) {
                        switchMode(.finance)
                    }
                }
            }

            Spacer(minLength: 0)

            Color.clear
                .frame(width: 40, height: 40)
        }
        .padding(.horizontal, 8)
        .frame(height: 50)
        .background(Color.white.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.separator.opacity(0.5))
                .frame(height: 0.5)
        }
    }

    private func topTabButton(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 17, weight: selected ? .semibold : .regular))
                    .foregroundColor(selected ? Theme.textPrimary : Theme.textSecondary)
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(selected ? Theme.blue : Color.clear)
                    .frame(width: 24, height: 3)
            }
            .frame(height: 40, alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func switchMode(_ newMode: EditorMode) {
        guard !isEditing else { return }
        mode = newMode
        if newMode == .finance, selectedDates.count > 1, let first = selectedDates.sorted().first {
            selectedDates = [first]
        }
    }

    // MARK: - 记工表单

    @ViewBuilder
    private var workForm: some View {
        projectDatePanel
        if !isEditing {
            kindTabs
        }
        switch kind {
        case .point:
            pointForm
        case .lump:
            lumpForm
        case .quantity:
            quantityForm
        }
        moneyRow
        noteRow
        photoSection
    }

    private var projectDatePanel: some View {
        VStack(spacing: 0) {
            Menu {
                ForEach(store.settings.projects) { p in
                    Button {
                        projectID = p.id
                    } label: {
                        if p.id == projectID {
                            Label(p.name, systemImage: "checkmark")
                        } else {
                            Text(p.name)
                        }
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    RowIcon(systemName: "cube")
                    Text("项目")
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textSecondary)
                    Text(project.name)
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.textTertiary)
                }
                .padding(.horizontal, 14)
                .frame(height: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider()
                .background(Theme.separator)
                .padding(.leading, 46)

            Button {
                showDateSheet = true
            } label: {
                HStack(spacing: 10) {
                    RowIcon(systemName: "clock")
                    Text("日期")
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textSecondary)
                    Text(dateTitle)
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer()
                    HStack(spacing: 2) {
                        if allowsMultiDate {
                            Text("可多选")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.textTertiary)
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Theme.textTertiary)
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.separator.opacity(0.6), lineWidth: 0.6)
        )
    }

    private var kindTabs: some View {
        HStack(spacing: 0) {
            ForEach(WorkKind.allCases) { k in
                Button {
                    kind = k
                    if k == .quantity {
                        let unit = unitName.trimmingCharacters(in: .whitespacesAndNewlines)
                        if unit.isEmpty || unit == "件" {
                            unitName = project.quantityUnit
                        }
                    }
                } label: {
                    VStack(spacing: 5) {
                        Text(k.title)
                            .font(.system(size: 16, weight: kind == k ? .semibold : .regular))
                            .foregroundColor(kind == k ? Theme.textPrimary : Theme.textSecondary)
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(kind == k ? Theme.blue : Color.clear)
                            .frame(width: 22, height: 3)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func blockLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(Theme.textSecondary)
            .padding(.leading, 4)
    }

    private var panelBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.separator.opacity(0.6), lineWidth: 0.6)
            )
    }

    // MARK: - 点工

    private var pointForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            blockLabel("上班")
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    PillButton(title: primaryWorkButtonTitle, selected: !isRest && !byHour) {
                        isRest = false
                        byHour = false
                        days = 1
                    }
                    PillButton(title: "选工天", systemImage: "pencil") {
                        numberPrompt = NumberPrompt(
                            kind: .workDays,
                            title: "上班工数（个工）",
                            initial: Fmt.days(days),
                            unitText: "个工"
                        )
                    }
                    PillButton(title: "选小时", systemImage: "arrow.up.arrow.down") {
                        numberPrompt = NumberPrompt(
                            kind: .workHours,
                            title: "上班小时数（按每天 \(Fmt.hours(standardHours)) 小时折算个工）",
                            initial: workHours > 0 ? Fmt.hours(workHours) : Fmt.hours(standardHours),
                            unitText: "小时"
                        )
                    }
                    PillButton(title: "休息", selected: isRest) {
                        selectRest()
                    }
                }

                HStack(spacing: 8) {
                    Menu {
                        ForEach(DayPart.allCases) { part in
                            Button {
                                dayPart = part
                            } label: {
                                if part == dayPart {
                                    Label(part.rawValue, systemImage: "checkmark")
                                } else {
                                    Text(part.rawValue)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(dayPart.rawValue)
                                .font(.system(size: 15, weight: .medium))
                            Image(systemName: "arrow.up.arrow.down")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundColor(Theme.textPrimary)
                        .frame(width: 112, height: 38)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Theme.chip))
                    }

                    Spacer()

                    if byHour && !isRest {
                        Text("\(Fmt.hours(workHours))小时 = \(Fmt.days(workHours / standardHours))个工")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.blue)
                    }
                }
            }
            .padding(12)
            .background(panelBackground)

            blockLabel("加班")
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    PillButton(title: "无加班", selected: overtimeHours <= 0) {
                        overtimeHours = 0
                    }
                    PillButton(title: "选工天", systemImage: "pencil") {
                        numberPrompt = NumberPrompt(
                            kind: .overtimeDays,
                            title: "加班天数（按每天 \(Fmt.hours(standardHours)) 小时折算）",
                            initial: overtimeHours > 0 ? Fmt.days(overtimeHours / standardHours) : "1",
                            unitText: "天"
                        )
                    }
                    PillButton(title: "选小时", systemImage: "arrow.up.arrow.down") {
                        numberPrompt = NumberPrompt(
                            kind: .overtimeHours,
                            title: "加班小时数",
                            initial: overtimeHours > 0 ? Fmt.hours(overtimeHours) : "2",
                            unitText: "小时"
                        )
                    }
                }
                if overtimeHours > 0 {
                    Text("已选加班 \(Fmt.hours(overtimeHours)) 小时")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.blue)
                        .padding(.leading, 2)
                }
            }
            .padding(12)
            .background(panelBackground)
        }
    }

    private func selectRest() {
        isRest = true
        byHour = false
        overtimeHours = 0
        if note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            note = "正常休息"
        }
    }

    // MARK: - 包工

    private var lumpForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            blockLabel("包工")
            VStack(alignment: .leading, spacing: 10) {
                Text("包工总价（元）")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textSecondary)
                HStack(spacing: 6) {
                    Text("¥")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(Theme.blue)
                    TextField("0.00", text: $lumpAmountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.blue)
                }
                Text("整包一口价，工钱直接按包工总价算")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textTertiary)
            }
            .padding(14)
            .background(panelBackground)
        }
    }

    // MARK: - 工量

    private var quantityForm: some View {
        VStack(alignment: .leading, spacing: 10) {
            blockLabel("工量")
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Text("数量")
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textSecondary)
                    TextField("0", text: $quantityText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                    Text(unitName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "件" : unitName)
                        .font(.system(size: 13))
                        .foregroundColor(Theme.textSecondary)
                        .frame(width: 34, alignment: .leading)
                }
                .frame(height: 48)

                Divider().background(Theme.separator)

                HStack(spacing: 10) {
                    Text("单位")
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textSecondary)
                    TextField("件", text: $unitName)
                        .multilineTextAlignment(.trailing)
                        .font(.system(size: 16))
                }
                .frame(height: 48)

                Divider().background(Theme.separator)

                HStack(spacing: 10) {
                    Text("单价（元）")
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textSecondary)
                    TextField("0.00", text: $unitPriceText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                }
                .frame(height: 48)
            }
            .padding(.horizontal, 14)
            .background(panelBackground)
        }
    }

    // MARK: - 工钱 / 备注 / 照片

    private var moneyRow: some View {
        Button {
            showAmountSheet = true
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(Theme.chip)
                        .frame(width: 24, height: 24)
                    Text("¥")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Theme.textSecondary)
                }
                Text("工钱")
                    .font(.system(size: 15))
                    .foregroundColor(Theme.textPrimary)
                Text("¥\(Fmt.money2(totalPay))")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.blue)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 3) {
                    if manualAmount != nil {
                        Text("已手动修改")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Theme.orange)
                        Text("自动 ¥\(Fmt.money2(autoPay))")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.textSecondary)
                    } else {
                        Text("自动计算")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.textSecondary)
                        Text("点此修改金额")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Theme.blue)
                    }
                }
                .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.textTertiary)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 58)
            .background(panelBackground)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var noteRow: some View {
        HStack(spacing: 10) {
            RowIcon(systemName: "bookmark")
            Text("备注")
                .font(.system(size: 15))
                .foregroundColor(Theme.textSecondary)
            TextField("请输入", text: $note)
                .font(.system(size: 15))
                .foregroundColor(Theme.textPrimary)
            if !note.isEmpty {
                Button {
                    note = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 50)
        .background(panelBackground)
    }

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                RowIcon(systemName: "photo")
                Text("照片")
                    .font(.system(size: 15))
                    .foregroundColor(Theme.textSecondary)
            }
            .padding(.leading, 4)

            Text("律师提醒：记工时最好能拍摄工作照片")
                .font(.system(size: 12))
                .foregroundColor(Theme.textTertiary)
                .padding(.leading, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(existingPhotos.filter { !removedPhotos.contains($0) }, id: \.self) { name in
                        photoThumb(url: store.photoURL(name)) {
                            removedPhotos.append(name)
                        }
                    }
                    ForEach(Array(newPhotos.enumerated()), id: \.offset) { index, data in
                        photoThumb(data: data) {
                            if index < newPhotos.count {
                                newPhotos.remove(at: index)
                            }
                        }
                    }
                    PhotosPicker(selection: $photoPickerItem, matching: .images) {
                        addPhotoTile
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 2)
            }
        }
        .padding(12)
        .background(panelBackground)
    }

    private func photoThumb(url: URL, onRemove: @escaping () -> Void) -> some View {
        ZStack(alignment: .topTrailing) {
            if let ui = UIImage(contentsOfFile: url.path) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 96, height: 78)
                    .clipped()
            } else {
                ZStack {
                    Theme.chip
                    Image(systemName: "photo")
                        .foregroundColor(Theme.textTertiary)
                }
                .frame(width: 96, height: 78)
            }
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 17))
                    .foregroundColor(.white)
                    .background(Circle().fill(Color.black.opacity(0.55)))
            }
            .buttonStyle(.plain)
            .padding(4)
        }
        .frame(width: 96, height: 78)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.separator, lineWidth: 0.6)
        )
    }

    private func photoThumb(data: Data, onRemove: @escaping () -> Void) -> some View {
        ZStack(alignment: .topTrailing) {
            if let ui = UIImage(data: data) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 96, height: 78)
                    .clipped()
            } else {
                Theme.chip.frame(width: 96, height: 78)
            }
            Button(action: onRemove) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 17))
                    .foregroundColor(.white)
                    .background(Circle().fill(Color.black.opacity(0.55)))
            }
            .buttonStyle(.plain)
            .padding(4)
        }
        .frame(width: 96, height: 78)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.separator, lineWidth: 0.6)
        )
    }

    private var addPhotoTile: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white)
                .frame(width: 108, height: 78)
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.blueSoft, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                .frame(width: 108, height: 78)
            VStack(spacing: 4) {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Theme.blue)
                Text("添加图片")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.blue)
            }
            .frame(width: 108, height: 78)

            Text("留证")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 3).fill(Theme.blue))
                .padding(3)
        }
        .frame(width: 108, height: 78)
    }

    // MARK: - 借支 / 结算表单

    @ViewBuilder
    private var financeForm: some View {
        projectDatePanel

        VStack(alignment: .leading, spacing: 10) {
            blockLabel("类型")
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    PillButton(title: "借支", selected: financeKind == .loan) {
                        financeKind = .loan
                    }
                    PillButton(title: "结算", selected: financeKind == .settle) {
                        financeKind = .settle
                    }
                }
                Text(financeKind == .loan ? "借支：向老板预支的钱" : "结算：老板已经结给你的工钱")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textTertiary)
            }
            .padding(12)
            .background(panelBackground)

            blockLabel("金额")
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text("¥")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(Theme.blue)
                    TextField("0.00", text: $financeAmountText)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.blue)
                }
                Text("\(financeKind.rawValue)金额（元）")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textTertiary)
            }
            .padding(14)
            .background(panelBackground)

            blockLabel("备注")
            HStack(spacing: 10) {
                RowIcon(systemName: "bookmark")
                TextField("请输入，如：预支生活费 / 结清工资", text: $note)
                    .font(.system(size: 15))
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 50)
            .background(panelBackground)
        }
    }

    // MARK: - 底部按钮

    @ViewBuilder
    private var bottomBar: some View {
        HStack(spacing: 12) {
            if isEditing {
                BottomBarButton(title: "删除", filled: false, destructive: true) {
                    showDeleteConfirm = true
                }
                BottomBarButton(title: "保存修改", filled: true) {
                    saveEdit()
                }
            } else if mode == .finance {
                BottomBarButton(title: "保存", filled: true) {
                    saveNewFinance()
                }
            } else {
                BottomBarButton(title: "保存 并再记一笔", filled: false) {
                    saveNewWork(continueAfter: true)
                }
                BottomBarButton(title: "保存", filled: true) {
                    saveNewWork(continueAfter: false)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            Color.white
                .ignoresSafeArea(edges: .bottom)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Theme.separator.opacity(0.7))
                        .frame(height: 0.5)
                }
        )
    }

    // MARK: - 数字弹窗结果

    private func applyPrompt(_ kind: NumberPrompt.Kind, value: Double) {
        switch kind {
        case .workDays:
            isRest = false
            byHour = false
            days = max(0, value)
        case .workHours:
            isRest = false
            byHour = true
            workHours = max(0, value)
        case .overtimeHours:
            if isRest { isRest = false }
            overtimeHours = max(0, value)
        case .overtimeDays:
            if isRest { isRest = false }
            overtimeHours = max(0, value) * standardHours
        }
    }

    // MARK: - 照片选择

    private func handlePhoto(_ item: PhotosPickerItem?) {
        guard let item = item else { return }
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            await MainActor.run {
                if let data = data, let ui = UIImage(data: data) {
                    let compressed = ui.jpegData(compressionQuality: 0.72) ?? data
                    newPhotos.append(compressed)
                }
                photoPickerItem = nil
            }
        }
    }

    // MARK: - 保存 / 删除

    private func makeRecord(for date: Date) -> WorkRecord {
        var r = context.record ?? WorkRecord(date: date, projectID: projectID)
        r.date = calendar.startOfDay(for: date)
        r.projectID = projectID
        r.kind = kind
        r.dayPart = dayPart
        r.isRest = (kind == .point) ? isRest : false
        r.byHour = (kind == .point) ? (byHour && !isRest) : false
        r.days = (kind == .point) ? days : 0
        r.workHours = (kind == .point && byHour && !isRest) ? workHours : 0
        r.overtimeHours = (kind == .point && !isRest) ? overtimeHours : 0
        r.lumpAmount = parseNumber(lumpAmountText)
        r.quantity = parseNumber(quantityText)
        r.unitPrice = parseNumber(unitPriceText)
        let trimmedUnit = unitName.trimmingCharacters(in: .whitespacesAndNewlines)
        r.unitName = trimmedUnit.isEmpty ? project.quantityUnit : trimmedUnit
        r.dayWage = project.dayWage
        r.overtimeRate = project.overtimeRate
        if let manual = manualAmount {
            r.manualAmount = ((max(0, manual)) * 100).rounded() / 100
        } else {
            r.manualAmount = nil
        }
        var text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if r.kind == .point && r.isRest && text.isEmpty {
            text = "正常休息"
        }
        r.note = text

        var names = existingPhotos.filter { !removedPhotos.contains($0) }
        for data in newPhotos {
            if let saved = store.savePhoto(data) {
                names.append(saved)
            }
        }
        r.photos = names
        return r.recalculated(standardHours: store.settings.standardHours)
    }

    private func saveNewWork(continueAfter: Bool) {
        guard !selectedDates.isEmpty else { return }
        let dates = selectedDates.sorted()
        let list = dates.map { makeRecord(for: $0) }
        store.addRecords(list)
        if continueAfter {
            resetForContinue()
        } else {
            finishAndDismiss()
        }
    }

    /// 关闭编辑页；如果是从“当日明细”里补记的，顺便把明细弹窗也关掉
    private func finishAndDismiss() {
        dismiss()
        if let onSaved = context.onSaved {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                onSaved()
            }
        }
    }

    private func resetForContinue() {
        isRest = false
        byHour = false
        days = 1
        workHours = 0
        overtimeHours = 0
        lumpAmountText = ""
        quantityText = ""
        unitPriceText = ""
        manualAmount = nil
        note = ""
        existingPhotos = []
        removedPhotos = []
        newPhotos = []
        if selectedDates.count > 1, let first = selectedDates.sorted().first {
            selectedDates = [first]
        }
    }

    private func saveNewFinance() {
        let date = selectedDates.sorted().first ?? Date()
        let item = FinanceRecord(
            date: calendar.startOfDay(for: date),
            projectID: projectID,
            kind: financeKind,
            amount: max(0, parseNumber(financeAmountText)),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        store.addFinance(item)
        finishAndDismiss()
    }

    private func saveEdit() {
        if let existing = context.record {
            var r = makeRecord(for: selectedDates.sorted().first ?? existing.date)
            r.id = existing.id
            r.createdAt = existing.createdAt
            store.updateRecord(r)
            store.deletePhotoFiles(removedPhotos)
            finishAndDismiss()
        } else if let fin = context.finance {
            var f = fin
            f.date = calendar.startOfDay(for: selectedDates.sorted().first ?? fin.date)
            f.projectID = projectID
            f.kind = financeKind
            f.amount = max(0, parseNumber(financeAmountText))
            f.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
            store.updateFinance(f)
            finishAndDismiss()
        }
    }

    private func deleteCurrent() {
        if let existing = context.record {
            store.deleteRecord(existing)
        } else if let fin = context.finance {
            store.deleteFinance(fin)
        }
        dismiss()
    }
}

private func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
