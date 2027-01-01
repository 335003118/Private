import SwiftUI
import UIKit

enum Theme {
    static let accent = Color(red: 0.98, green: 0.18, blue: 0.33)
    static let accentDeep = Color(red: 0.80, green: 0.05, blue: 0.20)
    static let green = Color(red: 0.16, green: 0.68, blue: 0.42)

    static let background = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1)
            : UIColor(red: 0.97, green: 0.97, blue: 0.98, alpha: 1)
    })

    static let card = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.13, green: 0.13, blue: 0.15, alpha: 1)
            : UIColor.white
    })
}
