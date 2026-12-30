import SwiftUI
import UIKit
import UniformTypeIdentifiers

private struct ExportedFile: Identifiable {
    let id = UUID()
    let url: URL
}

private struct ShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// “我的”页：项目入口、标准工时、坚果云云备份、导入导出、关于
struct SettingsView: View {
    @EnvironmentObject var store: WorkStore
    var onOpenProjects: () -> Void = {}

    @State private var exportItem: ExportedFile?
    @State private var showImporter: Bool = false
    @State private var showEraseConfirm: Bool = false
    @State private var alertMessage: String?

    private var project: WorkProject { store.currentProject }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("我的")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                    .padding(.top, 4)

                profileCard

                sectionTitle("记工设置")
                settingsCard

                sectionTitle("云备份（坚果云）")
                cloudCard

                sectionTitle("数据管理")
                dataCard

                sectionTitle("关于")
                aboutCard
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 28)
        }
        .background(Theme.background.ignoresSafeArea())
        .sheet(item: $exportItem) { item in
            ShareSheet(url: item.url)
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .confirmationDialog("清空全部记录？", isPresented: $showEraseConfirm) {
            Button("清空全部记工和借支/结算", role: .destructive) {
                store.eraseAllRecords()
                alertMessage = "已清空全部记录，项目和设置保留。"
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("只清空记录，项目和设置保留；清空后不能恢复，云端备份会在下次自动上传时被覆盖。")
        }
        .alert(
            "提示",
            isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )
        ) {
            Button("知道了", role: .cancel) { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "")
        }
    }

    // MARK: - 顶部卡片

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 52, height: 52)
                    Image(systemName: "calendar.badge.checkmark")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("苹果记工")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                    Text("v2.0 · 巨魔 TrollStore 版")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.9))
                }
                Spacer()
            }

            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("当前项目")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.85))
                    Text(project.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text("上班 \(Fmt.money(project.dayWage))元/个工 · 加班 \(Fmt.money(project.overtimeRate))元/小时")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.88))
                }
                Spacer()
                Button(action: onOpenProjects) {
                    Text("管理项目")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Theme.blueDeep)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(Capsule().fill(Color.white))
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.15)))
        }
        .padding(16)
        .background(
            LinearGradient(
                colors: [Theme.blueSoft, Theme.blue, Theme.blueDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .shadow(color: Theme.blue.opacity(0.18), radius: 10, x: 0, y: 5)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(Theme.textSecondary)
            .padding(.leading, 4)
            .padding(.top, 2)
    }

    // MARK: - 记工设置

    private var settingsCard: some View {
        VStack(spacing: 0) {
            Button(action: onOpenProjects) {
                HStack(spacing: 10) {
                    RowIcon(systemName: "cube")
                    VStack(alignment: .leading, spacing: 2) {
                        Text("记工项目")
                            .font(.system(size: 15))
                            .foregroundColor(Theme.textPrimary)
                        Text("上班、加班单价在项目里单独设置")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.textTertiary)
                    }
                    Spacer()
                    Text(project.name)
                        .font(.system(size: 13))
                        .foregroundColor(Theme.textSecondary)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Theme.textTertiary)
                }
                .padding(.horizontal, 14)
                .frame(height: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Divider().background(Theme.separator).padding(.leading, 46)

            HStack(spacing: 10) {
                RowIcon(systemName: "clock")
                VStack(alignment: .leading, spacing: 2) {
                    Text("每天标准工时")
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textPrimary)
                    Text("选小时记上班时按它折算个工，加班选工天也按它换算")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textTertiary)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                HStack(spacing: 8) {
                    Button {
                        store.updateStandardHours(store.settings.standardHours - 1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Theme.blue)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Theme.blueLight))
                    }
                    .buttonStyle(.plain)
                    Text("\(Fmt.hours(store.settings.standardHours))小时")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.textPrimary)
                        .frame(minWidth: 48)
                    Button {
                        store.updateStandardHours(store.settings.standardHours + 1)
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Theme.blue)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(Theme.blueLight))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.separator.opacity(0.75), lineWidth: 0.6)
        )
    }

    // MARK: - 云备份

    private func syncBinding<T>(_ keyPath: WritableKeyPath<SyncConfig, T>) -> Binding<T> {
        Binding(
            get: { store.syncConfig[keyPath: keyPath] },
            set: { newValue in
                var config = store.syncConfig
                config[keyPath: keyPath] = newValue
                store.updateSyncConfig(config)
            }
        )
    }

    private var cloudCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: syncBinding(\.enabled)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("启用坚果云自动备份")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Theme.textPrimary)
                    Text("换手机或重装后可以恢复全部记工")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textTertiary)
                }
            }
            .tint(Theme.blue)

            if store.syncConfig.enabled {
                VStack(alignment: .leading, spacing: 8) {
                    Text("坚果云账号（注册邮箱）")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                    TextField("name@example.com", text: syncBinding(\.username))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.emailAddress)
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.field))

                    Text("应用密码（在坚果云网页版“安全选项”里生成，不是登录密码）")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                    SecureField("应用密码", text: syncBinding(\.appPassword))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.field))

                    Text("云端文件地址")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.textSecondary)
                    TextField("https://dav.jianguoyun.com/dav/jigong-backup.json", text: syncBinding(\.serverURL))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .font(.system(size: 12))
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.field))

                    Toggle("记完账自动上传", isOn: syncBinding(\.autoUpload))
                        .font(.system(size: 14))
                        .tint(Theme.blue)
                }

                HStack(spacing: 10) {
                    Button {
                        Task {
                            store.syncMessage = await store.syncUpload()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            if store.isSyncing {
                                ProgressView()
                                    .tint(.white)
                                    .scaleEffect(0.8)
                            }
                            Text(store.isSyncing ? "同步中…" : "立即上传到云端")
                                .font(.system(size: 15, weight: .semibold))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(RoundedRectangle(cornerRadius: 8).fill(Theme.blue))
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isSyncing)

                    Button {
                        Task {
                            store.syncMessage = await store.syncDownload()
                        }
                    } label: {
                        Text("从云端恢复")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(Theme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.white))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.separator, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(store.isSyncing)
                }

                if !store.syncMessage.isEmpty {
                    Text(store.syncMessage)
                        .font(.system(size: 12))
                        .foregroundColor(store.syncMessage.contains("失败") ? Theme.danger : Theme.green)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let last = store.syncConfig.lastSyncAt {
                    Text("上次同步成功：\(Fmt.syncTime(last))")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textTertiary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("怎么获取应用密码：")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Theme.textSecondary)
                    Text("1. 电脑或手机浏览器登录坚果云网页版 jianguoyun.com\n2. 右上角账户信息 → 安全选项 → 第三方应用管理 → 添加应用密码\n3. 把生成的密码填到上面（不要填登录密码）\n4. 测一下「立即上传到云端」，显示上传成功即可")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8).fill(Theme.background))
            } else {
                Text("打开后填好坚果云账号和应用密码，记完账会自动把数据保存到坚果云；账号和密码只存在这台手机里，不会上传。")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .panel(padding: 14)
    }

    // MARK: - 数据管理

    private var dataCard: some View {
        VStack(spacing: 0) {
            dataRow(icon: "tablecells", title: "导出记工明细（CSV）", detail: "Excel、WPS 都能打开") {
                if let url = store.csvFileURL() {
                    exportItem = ExportedFile(url: url)
                } else {
                    alertMessage = "导出失败，请稍后再试。"
                }
            }
            Divider().background(Theme.separator).padding(.leading, 46)
            dataRow(icon: "shippingbox", title: "导出完整备份（JSON）", detail: "包含记工、借支结算和项目设置") {
                if let url = store.backupFileURL() {
                    exportItem = ExportedFile(url: url)
                } else {
                    alertMessage = "导出失败，请稍后再试。"
                }
            }
            Divider().background(Theme.separator).padding(.leading, 46)
            dataRow(icon: "square.and.arrow.down", title: "从备份恢复", detail: "选择之前导出的 JSON 备份文件") {
                showImporter = true
            }
            Divider().background(Theme.separator).padding(.leading, 46)
            dataRow(icon: "trash", title: "清空全部记录", detail: "保留项目和设置，删除后不能恢复", danger: true) {
                showEraseConfirm = true
            }
        }
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.separator.opacity(0.75), lineWidth: 0.6)
        )
    }

    private func dataRow(
        icon: String,
        title: String,
        detail: String,
        danger: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                RowIcon(systemName: icon, color: danger ? Theme.danger : Theme.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15))
                        .foregroundColor(danger ? Theme.danger : Theme.textPrimary)
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textTertiary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Theme.textTertiary)
            }
            .padding(.horizontal, 14)
            .frame(height: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            alertMessage = "选择文件失败：\(error.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                if let count = store.restore(from: data) {
                    alertMessage = "恢复成功：共恢复 \(count) 条记工记录。"
                } else {
                    alertMessage = "恢复失败：这个文件不是有效的记工备份。"
                }
            } catch {
                alertMessage = "读取备份失败：\(error.localizedDescription)"
            }
        }
    }

    // MARK: - 关于

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("版本")
                    .font(.system(size: 14))
                    .foregroundColor(Theme.textSecondary)
                Spacer()
                Text("2.0（TrollStore 巨魔免签版）")
                    .font(.system(size: 14))
                    .foregroundColor(Theme.textPrimary)
            }
            Divider().background(Theme.separator)
            Text("数据默认只保存在这台手机上；开启坚果云备份后，记完账会自动保存一份到你的坚果云网盘。卸载 App 前请先上传或导出备份。")
                .font(.system(size: 12))
                .foregroundColor(Theme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .panel(padding: 14)
    }
}
