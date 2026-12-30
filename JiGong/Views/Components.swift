import SwiftUI
import Foundation

// MARK: - 卡片背景

struct CardBackground: ViewModifier {
    var padding: CGFloat
    var cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Theme.separator.opacity(0.55), lineWidth: 0.5)
            )
    }
}

extension View {
    func card(padding: CGFloat = 16, cornerRadius: CGFloat = 20) -> some View {
        modifier(CardBackground(padding: padding, cornerRadius: cornerRadius))
    }
}

// MARK: - 本月 / 本年汇总大卡片

struct SummaryCard: View {
    let title: String
    let wage: Double
    let days: Int
    let hours: Double
    let overtime: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white.opacity(0.85))
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("¥")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                    Text(Fmt.money(wage))
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .foregroundColor(.white)
            }

            HStack(spacing: 0) {
                statItem(label: "出工", value: "\(days)", unit: "天")
                divider
                statItem(label: "工时", value: Fmt.hours(hours), unit: "小时")
                divider
                statItem(label: "加班", value: Fmt.hours(overtime), unit: "小时")
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Theme.accent, Theme.accentDeep],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .shadow(color: Theme.accent.opacity(0.28), radius: 14, x: 0, y: 6)
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.22))
            .frame(width: 1, height: 30)
            .padding(.horizontal, 12)
    }

    private func statItem(label: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.75))
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Text(unit)
                    .font(.system(size: 11, weight: .medium))
                    .opacity(0.85)
            }
            .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 单条记工记录行

struct RecordRow: View {
    let record: WorkRecord
    let wage: Double
    let onTap: () -> Void
    let onDelete: () -> Void

    private var detailText: String {
        if record.hours > 0 && record.overtimeHours > 0 {
            return "工时 \(Fmt.hours(record.hours)) 小时 · 加班 \(Fmt.hours(record.overtimeHours)) 小时"
        }
        if record.overtimeHours > 0 {
            return "仅加班 \(Fmt.hours(record.overtimeHours)) 小时"
        }
        return "工时 \(Fmt.hours(record.hours)) 小时"
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                VStack(spacing: 1) {
                    Text(Fmt.dayNumber(record.date))
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                    Text(Fmt.weekdayShort(record.date))
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundColor(Theme.accent)
                .frame(width: 44, height: 44)
                .background(Theme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(detailText)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if !record.note.isEmpty {
                        Text(record.note)
                            .font(.system(size: 12))
                            .foregroundColor(Theme.textSecondary)
                            .lineLimit(1)
                    } else {
                        Text("日薪 ¥\(Fmt.money(record.dailyWage)) / 天")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 6)

                Text("¥\(Fmt.money(wage))")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.green)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(12)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Theme.separator.opacity(0.55), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive, action: onDelete) {
                Label("删除", systemImage: "trash")
            }
        }
    }
}
