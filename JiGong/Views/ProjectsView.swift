import SwiftUI

private enum ProjectSheet: Identifiable {
    case new
    case edit(WorkProject)

    var id: String {
        switch self {
        case .new: return "new"
        case .edit(let p): return p.id.uuidString
        }
    }
}

/// 项目页：管理多个记工项目，各自有上班/加班单价
struct ProjectsView: View {
    @EnvironmentObject var store: WorkStore

    @State private var sheet: ProjectSheet?
    @State private var deleteTarget: WorkProject?

    private var calendar: Calendar { Calendar.current }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header

                ForEach(store.settings.projects) { project in
                    projectCard(project)
                }

                addButton
                    .padding(.top, 2)
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(Theme.background.ignoresSafeArea())
        .sheet(item: $sheet) { which in
            switch which {
            case .new:
                ProjectEditSheet(
                    project: WorkProject(name: "", dayWage: 169, overtimeRate: 17),
                    isNew: true,
                    standardHours: store.settings.standardHours
                ) { newProject in
                    store.addProject(newProject)
                }
            case .edit(let project):
                ProjectEditSheet(
                    project: project,
                    isNew: false,
                    standardHours: store.settings.standardHours
                ) { updated in
                    store.updateProject(updated)
                }
            }
        }
        .confirmationDialog(
            "删除项目「\(deleteTarget?.name ?? "")」？",
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            ),
            presenting: deleteTarget
        ) { project in
            Button("删除项目和它的全部记录", role: .destructive) {
                store.deleteProject(project)
                deleteTarget = nil
            }
            Button("取消", role: .cancel) { deleteTarget = nil }
        } message: { project in
            Text("会同时删除这个项目下的 \(store.records.filter { $0.projectID == project.id }.count) 条记工和 \(store.finances.filter { $0.projectID == project.id }.count) 条借支/结算，不能恢复。")
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("项目")
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(Theme.textPrimary)
            Spacer()
            Button {
                sheet = .new
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("新建项目")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(Capsule().fill(Theme.blue))
            }
            .buttonStyle(.plain)
        }
    }

    private func projectCard(_ project: WorkProject) -> some View {
        let isCurrent = project.id == store.currentProject.id
        let monthRecords = store.records(projectID: project.id, inMonthOf: Date())
        let monthAmount = store.totalAmount(monthRecords)
        let monthDays = store.totalWorkDays(monthRecords)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Text(project.name)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(Theme.textPrimary)
                                .lineLimit(1)
                            if isCurrent {
                                Text("当前")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Theme.blue))
                            }
                        }
                        Text("上班 \(Fmt.money(project.dayWage))元/个工 · \(project.overtimeDisplayText)")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.textSecondary)
                        HStack(spacing: 8) {
                            Text("本月工钱 ¥\(Fmt.money(monthAmount))")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Theme.blue)
                            Text("·")
                                .foregroundColor(Theme.textTertiary)
                            Text("\(Fmt.days(monthDays)) 个工")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.textSecondary)
                            Text("·")
                                .foregroundColor(Theme.textTertiary)
                            Text("\(monthRecords.count) 笔")
                                .font(.system(size: 12))
                                .foregroundColor(Theme.textSecondary)
                        }
                    }
                    Spacer(minLength: 4)
                    Menu {
                        Button {
                            sheet = .edit(project)
                        } label: {
                            Label("修改项目", systemImage: "pencil")
                        }
                        if !isCurrent {
                            Button {
                                store.selectProject(project.id)
                            } label: {
                                Label("设为当前项目", systemImage: "checkmark.circle")
                            }
                        }
                        if store.settings.projects.count > 1 {
                            Button(role: .destructive) {
                                deleteTarget = project
                            } label: {
                                Label("删除项目", systemImage: "trash")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.textSecondary)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(Theme.chip))
                    }
                }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isCurrent ? Theme.blue.opacity(0.65) : Theme.separator.opacity(0.75), lineWidth: isCurrent ? 1.2 : 0.6)
        )
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onTapGesture {
            if !isCurrent {
                store.selectProject(project.id)
            }
        }
        .contextMenu {
            Button {
                sheet = .edit(project)
            } label: {
                Label("修改项目", systemImage: "pencil")
            }
            if store.settings.projects.count > 1 {
                Button(role: .destructive) {
                    deleteTarget = project
                } label: {
                    Label("删除项目", systemImage: "trash")
                }
            }
        }
    }

    private var addButton: some View {
        Button {
            sheet = .new
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .semibold))
                Text("新建记工项目")
                    .font(.system(size: 15, weight: .medium))
            }
            .foregroundColor(Theme.blue)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.blueSoft.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            )
        }
        .buttonStyle(.plain)
    }
}
