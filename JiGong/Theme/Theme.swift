import SwiftUI
import UIKit

/// 全局配色：暖橘主色 + 米白底色，自动适配深色模式
enum Theme {
    static let accent = Color(red: 0.91, green: 0.38, blue: 0.22)
    static let accentDeep = Color(red: 0.78, green: 0.27, blue: 0.14)
    static let green = Color(red: 0.13, green: 0.60, blue: 0.40)
    static let danger = Color(red: 0.86, green: 0.22, blue: 0.20)

    static let background = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1)
        }
        return UIColor(red: 0.97, green: 0.955, blue: 0.94, alpha: 1)
    })

    static let card = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.125, green: 0.125, blue: 0.145, alpha: 1)
        }
        return UIColor.white
    })

    static let textPrimary = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(white: 0.95, alpha: 1)
        }
        return UIColor(red: 0.14, green: 0.13, blue: 0.12, alpha: 1)
    })

    static let textSecondary = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(white: 0.62, alpha: 1)
        }
        return UIColor(red: 0.50, green: 0.48, blue: 0.46, alpha: 1)
    })

    static let separator = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(white: 0.23, alpha: 1)
        }
        return UIColor(red: 0.90, green: 0.885, blue: 0.87, alpha: 1)
    })

    static let field = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.17, green: 0.17, blue: 0.19, alpha: 1)
        }
        return UIColor(red: 0.96, green: 0.95, blue: 0.94, alpha: 1)
    })
}
