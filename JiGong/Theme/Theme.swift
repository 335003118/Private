import SwiftUI
import UIKit

/// 全局配色：照着截图做的蓝白风格
enum Theme {
    static let blue = Color(red: 0.24, green: 0.48, blue: 0.96)
    static let blueDeep = Color(red: 0.16, green: 0.36, blue: 0.90)
    static let blueLight = Color(red: 0.90, green: 0.94, blue: 1.00)
    static let blueSoft = Color(red: 0.42, green: 0.63, blue: 0.98)
    static let borderBlue = Color(red: 0.83, green: 0.89, blue: 0.99)

    static let orange = Color(red: 0.98, green: 0.62, blue: 0.10)
    static let green = Color(red: 0.15, green: 0.69, blue: 0.44)
    static let danger = Color(red: 0.90, green: 0.24, blue: 0.20)

    static let accent = blue
    static let accentDeep = blueDeep

    static let background = Color(red: 0.975, green: 0.98, blue: 0.992)
    static let card = Color.white
    static let field = Color(red: 0.945, green: 0.955, blue: 0.97)
    static let chip = Color(red: 0.945, green: 0.955, blue: 0.972)
    static let separator = Color(red: 0.90, green: 0.92, blue: 0.95)

    static let textPrimary = Color(red: 0.10, green: 0.11, blue: 0.13)
    static let textSecondary = Color(red: 0.46, green: 0.49, blue: 0.54)
    static let textTertiary = Color(red: 0.62, green: 0.65, blue: 0.70)
}
