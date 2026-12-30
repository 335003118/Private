import SwiftUI

enum EditorMode {
    case work
    case finance
}

/// 打开记工 / 修改记工 / 借支结算编辑页时带的上下文
struct EditorContext: Identifiable {
    let id = UUID()
    var record: WorkRecord? = nil
    var finance: FinanceRecord? = nil
    var mode: EditorMode = .work
    var date: Date = Date()
    var projectID: UUID? = nil
    /// 从“当日明细”里新建保存后，顺便把明细弹窗也关掉，直接回日历
    var onSaved: (() -> Void)? = nil
}

struct RootView: View {
    @EnvironmentObject var store: WorkStore
    /// 0 日历，1 统计，3 项目，4 我的
    @State private var tab: Int = 0
    @State private var editorContext: EditorContext?

    var body: some View {
        Group {
            switch tab {
            case 0:
                HomeView(onOpenSettings: { tab = 4 })
            case 1:
                StatsView()
            case 3:
                ProjectsView()
            default:
                SettingsView(onOpenProjects: { tab = 3 })
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BottomTabBar(tab: $tab) {
                editorContext = EditorContext(mode: .work, date: Date(), projectID: store.currentProject.id)
            }
        }
        .fullScreenCover(item: $editorContext) { context in
            RecordEditorView(context: context)
                .environmentObject(store)
        }
        .preferredColorScheme(.light)
    }
}

/// 底部导航：日历 / 统计 / 蓝色＋ / 项目 / 我的（照截图：只有文字，没有图标）
struct BottomTabBar: View {
    @Binding var tab: Int
    var onPlus: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            tabButton("日历", index: 0)
            tabButton("统计", index: 1)

            Button(action: onPlus) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 46, height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.blue)
                    )
                    .shadow(color: Theme.blue.opacity(0.25), radius: 6, x: 0, y: 3)
            }
            .buttonStyle(.plain)
            .frame(width: 68)

            tabButton("项目", index: 3)
            tabButton("我的", index: 4)
        }
        .frame(height: 54)
        .padding(.horizontal, 8)
        .background(
            Color.white
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.separator.opacity(0.65))
                .frame(height: 0.5)
        }
    }

    private func tabButton(_ title: String, index: Int) -> some View {
        Button {
            tab = index
        } label: {
            Text(title)
                .font(.system(size: 16, weight: tab == index ? .bold : .regular))
                .foregroundColor(tab == index ? Theme.textPrimary : Theme.textSecondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
    }
}
