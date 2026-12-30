import SwiftUI
import Foundation
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: WorkStore

    @State private var showEraseDialog = false
    @State private var showRestoreDialog = false
    @State private var showCloudRestoreDialog = false
    @State private var showImporter = false
    @State private var pendingRestoreData: Data?
    @State private var alertMessage = ""
    @State private var showAlert = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 16) {
                    header
                    payCard
                    cloudCard
                    dataCard
                    aboutCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 40)
            }
        }
        .alert("提示", isPresented: $showAlert) {
            Button("好的", role: .cancel) {
            }
        } message: {
            Text(alertMessage)
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            handleImport(result)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("设置")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.textPrimary)
                Text("先把工钱算清楚")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.textSecondary)
            }
            Spacer()
        }
        .padding(.top, 6)
    }

    // MARK: - 计薪设置

    private var payCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("计薪设置")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.textPrimary)

            settingField(title: "默认日薪", unit: "元/天", value: binding(\.dailyWage))

            divider

            HStack {
                Text("每日标准工时")
                    .font(.system(size: 15))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                stepButton(systemName: "minus") {
                    updateSettings { $0.standardHours = max(1, $0.standardHours - 0.5) }
                }
                Text("\(Fmt.hours(store.settings.standardHours)) 小时")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(Theme.textPrimary)
                    .frame(minWidth: 62)
                    .multilineTextAlignment(.trailing)
                stepButton(systemName: "plus") {
                    updateSettings { $0.standardHours = min(24, $0.standardHours + 0.5) }
                }
            }

            divider

            settingField(title: "加班时薪", unit: "元/小时", value: binding(\.overtimeRate))

            Button {
                updateSettings { settings in
                    let standard = max(settings.standardHours, 1)
                    settings.overtimeRate = (settings.dailyWage / standard * 1.5 * 100).rounded() / 100
                }
            } label: {
                Text("按 1.5 倍自动算加班时薪")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.accent.opacity(0.10), in: Capsule())
            }
            .buttonStyle(.plain)

            Text("当天工资 = 日薪 ÷ 标准工时 × 正常工时 + 加班时薪 × 加班工时。改日薪只影响之后新记的日期，旧记录保持原来的日薪。")
                .font(.system(size: 11))
                .foregroundColor(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 16, cornerRadius: 20)
    }

    private func binding(_ keyPath: WritableKeyPath<AppSettings, Double>) -> Binding<Double> {
        Binding<Double>(
            get: {
                store.settings[keyPath: keyPath]
            },
            set: { newValue in
                updateSettings { current in
                    current[keyPath: keyPath] = newValue
                }
            }
        )
    }

    private func updateSettings(_ change: (inout AppSettings) -> Void) {
        var current = store.settings
        change(&current)
        store.updateSettings(current)
    }

    private func settingField(title: String, unit: String, value: Binding<Double>) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15))
                .foregroundColor(Theme.textPrimary)
            Spacer()
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(Theme.textPrimary)
                .frame(width: 84)
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(Theme.field, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(unit)
                .font(.system(size: 12))
                .foregroundColor(Theme.textSecondary)
                .frame(width: 52, alignment: .leading)
        }
    }

    private func stepButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Theme.accent)
                .frame(width: 28, height: 28)
                .background(Theme.accent.opacity(0.12), in: Circle())
        }
        .buttonStyle(.plain)
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.separator.opacity(0.7))
            .frame(height: 0.6)
    }

    // MARK: - 云备份（坚果云 WebDAV）

    private var cloudCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("云备份（坚果云）")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Theme.textPrimary)
                Spacer()
                Toggle("", isOn: syncBinding(\.enabled))
                    .labelsHidden()
                    .tint(Theme.accent)
            }

            if store.syncConfig.enabled {
                cloudField(title: "坚果云账号（邮箱）") {
                    TextField("name@example.com", text: syncBinding(\.username))
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textPrimary)
                        .padding(10)
                        .background(Theme.field, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                cloudField(title: "应用密码（不是坚果云登录密码）") {
                    SecureField("在坚果云「安全选项」里生成的应用密码", text: syncBinding(\.appPassword))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textPrimary)
                        .padding(10)
                        .background(Theme.field, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                cloudField(title: "云端文件地址") {
                    TextField("https://dav.jianguoyun.com/dav/jigong-backup.json", text: syncBinding(\.serverURL))
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.system(size: 13))
                        .foregroundColor(Theme.textPrimary)
                        .padding(10)
                        .background(Theme.field, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                Toggle(isOn: syncBinding(\.autoUpload)) {
                    Text("记工变动后自动上传")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.textPrimary)
                }
                .tint(Theme.accent)

                HStack(spacing: 10) {
                    Button {
                        Task { @MainActor in
                            let message = await store.syncUpload()
                            showResult(message)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if store.isSyncing {
                                ProgressView()
                                    .scaleEffect(0.8)
                            }
                            Text("立即上传到云端")
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(syncReady ? Theme.accent : Theme.separator, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!syncReady || store.isSyncing)

                    Button {
                        showCloudRestoreDialog = true
                    } label: {
                        Text("从云端恢复")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(syncReady ? Theme.accent : Theme.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(syncReady ? Theme.accent : Theme.separator, lineWidth: 1.2)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!syncReady || store.isSyncing)
                    .confirmationDialog("从云端恢复会覆盖本机全部数据", isPresented: $showCloudRestoreDialog, titleVisibility: .visible) {
                        Button("确定从云端恢复", role: .destructive) {
                            Task { @MainActor in
                                let message = await store.syncDownload()
                                showResult(message)
                            }
                        }
                        Button("取消", role: .cancel) {
                        }
                    } message: {
                        Text("会用坚果云上的备份替换本机现有的记录和计薪设置。")
                    }
                }

                if !store.syncMessage.isEmpty {
                    Text(store.syncMessage)
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let last = store.syncConfig.lastSyncAt {
                    Text("上次同步成功：\(Fmt.syncTime(last))")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.textSecondary)
                }

                Text("怎么拿应用密码：电脑浏览器登录坚果云网页版 → 右上角账户信息 → 安全选项 → 第三方应用管理 → 添加应用密码（名字随便填，比如“苹果记工”）→ 复制那串密码填到上面。\n云备份只上传记工记录和计薪设置，不上传账号密码；第一次上传会在你的坚果云根目录生成 jigong-backup.json。")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("打开右上角开关，填好坚果云账号和应用密码，就能把记工数据保存到自己的坚果云网盘；换手机或重装后点「从云端恢复」即可找回。")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card(padding: 16, cornerRadius: 20)
    }

    private var syncReady: Bool {
        store.syncConfig.isReady
    }

    private func cloudField<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12))
                .foregroundColor(Theme.textSecondary)
            content()
        }
    }

    private func syncBinding<T>(_ keyPath: WritableKeyPath<SyncConfig, T>) -> Binding<T> {
        Binding<T>(
            get: {
                store.syncConfig[keyPath: keyPath]
            },
            set: { newValue in
                var config = store.syncConfig
                config[keyPath: keyPath] = newValue
                store.updateSyncConfig(config)
            }
        )
    }

    private func showResult(_ message: String) {
        store.syncMessage = message
        alertMessage = message
        showAlert = true
    }

    // MARK: - 数据管理

    private var dataCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("数据管理")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.textPrimary)

            if let csvURL = store.csvFileURL() {
                ShareLink(item: csvURL) {
                    actionRow(icon: "tablecells", title: "导出 CSV 表格", subtitle: "可用 Excel / WPS 打开，共 \(store.records.count) 条", color: Theme.green)
                }
                .buttonStyle(.plain)
            }

            divider

            if let backupURL = store.backupFileURL() {
                ShareLink(item: backupURL) {
                    actionRow(icon: "internaldrive", title: "导出备份文件", subtitle: "记录 + 设置，换手机或重装前先备份", color: Theme.accent)
                }
                .buttonStyle(.plain)
            }

            divider

            Button {
                showImporter = true
            } label: {
                actionRow(icon: "arrow.counterclockwise", title: "从备份恢复", subtitle: "选择之前导出的 .json 备份文件", color: .blue)
            }
            .buttonStyle(.plain)
            .confirmationDialog("从备份恢复会覆盖当前全部数据", isPresented: $showRestoreDialog, titleVisibility: .visible) {
                Button("确定恢复", role: .destructive) {
                    confirmRestore()
                }
                Button("取消", role: .cancel) {
                    pendingRestoreData = nil
                }
            } message: {
                Text("将用所选备份文件替换当前全部记录和设置。")
            }

            divider

            Button {
                showEraseDialog = true
            } label: {
                actionRow(icon: "trash", title: "清空全部记录", subtitle: "不可恢复，建议先导出备份", color: Theme.danger)
            }
            .buttonStyle(.plain)
            .confirmationDialog("清空全部记工记录？", isPresented: $showEraseDialog, titleVisibility: .visible) {
                Button("清空全部记录", role: .destructive) {
                    eraseAll()
                }
                Button("取消", role: .cancel) {
                }
            } message: {
                Text("清空后无法找回。")
            }
        }
        .card(padding: 16, cornerRadius: 20)
    }

    private func actionRow(icon: String, title: String, subtitle: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(color)
                .frame(width: 34, height: 34)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Theme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.textSecondary)
        }
        .contentShape(Rectangle())
    }

    // MARK: - 关于

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("关于")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Theme.textPrimary)
            infoRow(label: "版本", value: "1.1")
            infoRow(label: "数据存储", value: "本机保存，可选坚果云备份")
            Text("所有记工数据都存在手机里；开启「云备份」后会额外上传一份到自己的坚果云。卸载 App 会清空本机数据，重装或换手机前请先导出备份或开启云备份。")
                .font(.system(size: 11))
                .foregroundColor(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .card(padding: 16, cornerRadius: 20)
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 13))
                .foregroundColor(Theme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Theme.textPrimary)
        }
    }

    // MARK: - 操作

    private func eraseAll() {
        store.eraseAll()
        alertMessage = "已清空全部记工记录。"
        showAlert = true
    }

    private func handleImport(_ result: Result<URL, Error>) {
        switch result {
        case .success(let url):
            let accessing = url.startAccessingSecurityScopedResource()
            let data = try? Data(contentsOf: url)
            if accessing {
                url.stopAccessingSecurityScopedResource()
            }
            if let data = data, store.canRestore(data) {
                pendingRestoreData = data
                showRestoreDialog = true
            } else {
                alertMessage = "恢复失败：这个文件不是有效的记工备份。"
                showAlert = true
            }
        case .failure(let error):
            alertMessage = "恢复失败：\(error.localizedDescription)"
            showAlert = true
        }
    }

    private func confirmRestore() {
        guard let data = pendingRestoreData else { return }
        pendingRestoreData = nil
        if let count = store.restore(from: data) {
            alertMessage = "恢复成功，共恢复 \(count) 条记工记录。"
        } else {
            alertMessage = "恢复失败：这个文件不是有效的记工备份。"
        }
        showAlert = true
    }
}
