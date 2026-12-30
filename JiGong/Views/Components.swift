import SwiftUI

// MARK: - 白色卡片

struct PanelModifier: ViewModifier {
    var padding: CGFloat = 16
    var radius: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Color.white, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Theme.separator.opacity(0.75), lineWidth: 0.6)
            )
    }
}

extension View {
    func panel(padding: CGFloat = 16, radius: CGFloat = 16) -> some View {
        modifier(PanelModifier(padding: padding, radius: radius))
    }
}

// MARK: - 圆角小按钮（1个工 / 选工天 / 补休…）

struct PillButton: View {
    let title: String
    var selected: Bool
    var systemImage: String?
    var action: () -> Void

    init(title: String, selected: Bool = false, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.selected = selected
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let systemImage = systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 11, weight: .semibold))
                }
            }
            .foregroundColor(selected ? .white : Theme.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 38)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(selected ? Theme.blue : Theme.chip)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 表单行左侧图标

struct RowIcon: View {
    let systemName: String
    var color: Color = Theme.textSecondary

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 15, weight: .medium))
            .foregroundColor(color)
            .frame(width: 22, height: 22)
    }
}

// MARK: - 蓝色渐变的工钱汇总卡（首页 / 统计页）

struct SummaryCard: View {
    let title: String
    let amount: Double
    let workDays: Double
    let overtimeHours: Double
    let quantityCount: Int
    @Binding var hidden: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.system(size: 15, weight: .regular))
                        .foregroundColor(.white.opacity(0.92))
                    Button {
                        hidden.toggle()
                    } label: {
                        Image(systemName: hidden ? "eye.slash" : "eye")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.white.opacity(0.95))
                    }
                    .buttonStyle(.plain)
                }
                Text(hidden ? "****" : Fmt.money(amount))
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }

            Spacer(minLength: 4)

            VStack(alignment: .trailing, spacing: 7) {
                statLine(label: "上班", value: Fmt.days(workDays), unit: "个工")
                statLine(label: "加班", value: Fmt.hours(overtimeHours), unit: "小时")
                statLine(label: "工量", value: "\(quantityCount)", unit: "笔")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Theme.blueSoft, Theme.blue, Theme.blueDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .shadow(color: Theme.blue.opacity(0.20), radius: 10, x: 0, y: 5)
    }

    private func statLine(label: String, value: String, unit: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(label)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.92))
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            Text(unit)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.92))
        }
        .lineLimit(1)
    }
}

// MARK: - 底部主按钮

struct BottomBarButton: View {
    let title: String
    var filled: Bool
    var destructive: Bool
    var action: () -> Void

    init(title: String, filled: Bool = true, destructive: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.filled = filled
        self.destructive = destructive
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(textColor)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(filled ? (destructive ? Color.white : Theme.blue) : Color.white)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(borderColor, lineWidth: filled && !destructive ? 0 : 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var textColor: Color {
        if destructive { return Theme.danger }
        return filled ? .white : Theme.textPrimary
    }

    private var borderColor: Color {
        if destructive { return Theme.danger.opacity(0.85) }
        return filled ? Color.clear : Theme.separator
    }
}
