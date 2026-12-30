import SwiftUI

/// 点某一天弹出的当日明细：可以新增、修改、删除这一天的记工和借支/结算
struct DayDetailView: View {
    @EnvironmentObject var store: WorkStore
    @Environment(\.dismiss) private var dismiss

    let date: Date
    let projectID: UUID

    @State private var editorContext: EditorContext?
    @State private var recordToDelete: WorkRecord?
    @State private var financeToDelete: FinanceRecord?

    private var dayRecords: [WorkRecord] {
        store.records(on: date, projectID: projectID)
    }

    private var dayFinances: [FinanceRecord] {
        store.finances(on: date, projectID: projectID)
    }

    private var totalAmount: Double {
        store.totalAmount(dayRecords)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 12) {
                    headerCard
                    actionButtons

                    if dayRecords.isEmpty && dayFinances.isEmpty {
                        emptyView
                    }

                    if !dayRecords.isEmpty {
                        sectionTitle("记工")
                        ForEach(dayRecords) { record in
                            recordCard(record)
                        }
                    }

                    if !dayFinances.isEmpty {
                        sectionTitle("借支 / 结算")
                        ForEach(dayFinances) { item in
                            financeCard(item)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("\(Fmt.shortDay(date)) \(Fmt.weekdayShort(date))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }
                        .foregroundColor(Theme.blue)
                }
            }
            .fullScreenCover(item: $editorContext) { context in
                RecordEditorView(context: context)
                    .environmentObject(store)
            }
            .confirmationDialog(
                "删除这条记录？",
                isPresented: Binding(
                    get: { recordToDelete != nil },
                    set: { if !$0 { recordToDelete = nil } }
                ),
                presenting: recordToDelete
            ) { record in
                Button("删除", role: .destructive) {
                    store.deleteRecord(record)
                    recordToDelete = nil
                }
                Button("取消", role: .cancel) { recordToDelete = nil }
            } message: { record in
                Text("\(record.kind.title) \(Fmt.money(record.amount)) 元 · 删除后不能恢复")
            }
            .confirmationDialog(
                "删除这条\(financeToDelete?.kind.rawValue ?? "")？",
                isPresented: Binding(
                    get: { financeToDelete != nil },
                    set: { if !$0 { financeToDelete = nil } }
                ),
                presenting: financeToDelete
            ) { item in
                Button("删除", role: .destructive) {
                    store.deleteFinance(item)
                    financeToDelete = nil
                }
                Button("取消", role: .cancel) { financeToDelete = nil }
            }
        }
        .presentationDetents([.fraction(0.6)])
    }

    // MARK: - 顶部

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Fmt.editorDate(date))
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(Theme.textPrimary)
                    Text("农历 \(LunarCalendar.text(for: date)) · \(store.settings.projectName(projectID))")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("当日工钱(元)")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                    Text(Fmt.money2(totalAmount))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.blue)
                }
            }
            Divider().background(Theme.separator)
            HStack(spacing: 18) {
                miniStat("上班", "\(Fmt.days(store.totalWorkDays(dayRecords))) 个工")
                miniStat("加班", "\(Fmt.hours(store.totalOvertimeHours(dayRecords))) 小时")
                miniStat("记录", "\(dayRecords.count) 笔")
            }
        }
        .panel(padding: 16)
    }

    private func miniStat(_ title: String, _ value: String) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 12))
                .foregroundColor(Theme.textSecondary)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.textPrimary)
        }
    }

    private var actionButtons: some View {
        HStack(spacing: 10) {
            Button {
                editorContext = EditorContext(record: nil, mode: .work, date: date, projectID: projectID, onSaved: { dismiss() })
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                    Text("记工")
                        .font(.system(size: 15, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 42)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.blue))
            }
            .buttonStyle(.plain)

            Button {
                editorContext = EditorContext(finance: nil, mode: .finance, date: date, projectID: projectID, onSaved: { dismiss() })
            } label: {
                Text("记借支 / 结算")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.white))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.separator, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    private var emptyView: some View {
        VStack(spacing: 8) {
            Image(systemName: "calendar.badge.plus")
                .font(.system(size: 30))
                .foregroundColor(Theme.blueSoft)
            Text("这一天还没有记工")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Theme.textPrimary)
            Text("点上面的「记工」补一笔，或者记休息")
                .font(.system(size: 13))
                .foregroundColor(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .panel(padding: 16)
    }

    private func sectionTitle(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.textSecondary)
            Spacer()
        }
        .padding(.top, 4)
        .padding(.horizontal, 4)
    }

    // MARK: - 记录卡片

    private func recordCard(_ record: WorkRecord) -> some View {
        Button {
            editorContext = EditorContext(record: record, mode: .work, date: record.date, projectID: record.projectID)
        } label: {
            HStack(spacing: 12) {
                Text(kindBadge(record.kind))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Theme.blue)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Theme.blueLight))

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(record.kind.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.textPrimary)
                        if record.isRest {
                            Text("休息")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(Theme.green)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(RoundedRectangle(cornerRadius: 3).fill(Theme.green.opacity(0.12)))
                        }
                        if !record.photos.isEmpty {
                            HStack(spacing: 2) {
                                Image(systemName: "photo")
                                    .font(.system(size: 9))
                                Text("\(record.photos.count)")
                                    .font(.system(size: 10))
                            }
                            .foregroundColor(Theme.textSecondary)
                        }
                    }
                    Text(record.detailText)
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                        .lineLimit(2)
                    if !record.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(record.note)
                            .font(.system(size: 12))
                            .foregroundColor(Theme.textSecondary)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 6) {
                    Text("¥\(Fmt.money(record.amount))")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.textPrimary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.textTertiary)
                }
            }
            .padding(14)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.separator.opacity(0.75), lineWidth: 0.6)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                editorContext = EditorContext(record: record, mode: .work, date: record.date, projectID: record.projectID)
            } label: {
                Label("修改", systemImage: "pencil")
            }
            Button(role: .destructive) {
                recordToDelete = record
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    private func financeCard(_ item: FinanceRecord) -> some View {
        Button {
            editorContext = EditorContext(finance: item, mode: .finance, date: item.date, projectID: item.projectID)
        } label: {
            HStack(spacing: 12) {
                Text(item.kind == .loan ? "借" : "结")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(item.kind == .loan ? Theme.orange : Theme.green)
                    .frame(width: 34, height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill((item.kind == .loan ? Theme.orange : Theme.green).opacity(0.12))
                    )

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.kind.rawValue)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.textPrimary)
                    if !item.note.isEmpty {
                        Text(item.note)
                            .font(.system(size: 12))
                            .foregroundColor(Theme.textSecondary)
                            .lineLimit(2)
                    }
                }
                Spacer()
                Text("¥\(Fmt.money(item.amount))")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(item.kind == .loan ? Theme.orange : Theme.green)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.textTertiary)
            }
            .padding(14)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.separator.opacity(0.75), lineWidth: 0.6)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                editorContext = EditorContext(finance: item, mode: .finance, date: item.date, projectID: item.projectID)
            } label: {
                Label("修改", systemImage: "pencil")
            }
            Button(role: .destructive) {
                financeToDelete = item
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    private func kindBadge(_ kind: WorkKind) -> String {
        switch kind {
        case .point: return "点"
        case .lump: return "包"
        case .quantity: return "量"
        }
    }
}
