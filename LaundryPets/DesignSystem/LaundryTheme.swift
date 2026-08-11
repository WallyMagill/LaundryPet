import SwiftUI

@MainActor
enum LaundryTheme {
    static let cornerRadius: CGFloat = 16
    static let compactCornerRadius: CGFloat = 12
    static let contentSpacing: CGFloat = 20
    static let minimumTouchTarget: CGFloat = 44

    /// A stable dark foreground for controls filled with the yellow action color.
    static let actionInk = Color(
        uiColor: UIColor(red: 20 / 255, green: 48 / 255, blue: 77 / 255, alpha: 1)
    )

    /// Interactive tint remains visible against both system light and dark surfaces.
    static let accent = Color.adaptive(
        light: UIColor(red: 22 / 255, green: 105 / 255, blue: 169 / 255, alpha: 1),
        dark: UIColor(red: 112 / 255, green: 194 / 255, blue: 1, alpha: 1)
    )

    /// Small supporting copy remains subdued while meeting WCAG AA in both appearances.
    static let secondaryInk = Color(uiColor: secondaryInkUIColor)

    /// Inline destructive actions need stronger contrast than the system red supplies on light canvas.
    static let destructive = Color.adaptive(
        light: UIColor(red: 178 / 255, green: 45 / 255, blue: 40 / 255, alpha: 1),
        dark: UIColor(red: 1, green: 155 / 255, blue: 139 / 255, alpha: 1)
    )

    /// Secondary copy over the bright textile sky uses dark ink in light mode and cloud in dark mode.
    static let horizonDetail = Color.adaptive(
        light: UIColor(red: 8 / 255, green: 32 / 255, blue: 51 / 255, alpha: 1),
        dark: UIColor(red: 222 / 255, green: 235 / 255, blue: 242 / 255, alpha: 1)
    )

    static let ink = Color.adaptive(
        light: UIColor(red: 20 / 255, green: 48 / 255, blue: 77 / 255, alpha: 1),
        dark: UIColor(red: 234 / 255, green: 244 / 255, blue: 250 / 255, alpha: 1)
    )

    static let sky = Color.adaptive(
        light: UIColor(red: 41 / 255, green: 143 / 255, blue: 211 / 255, alpha: 1),
        dark: UIColor(red: 12 / 255, green: 49 / 255, blue: 76 / 255, alpha: 1)
    )

    static let deepSky = Color.adaptive(
        light: UIColor(red: 22 / 255, green: 105 / 255, blue: 169 / 255, alpha: 1),
        dark: UIColor(red: 8 / 255, green: 32 / 255, blue: 51 / 255, alpha: 1)
    )

    static let sun = Color.adaptive(
        light: UIColor(red: 1, green: 199 / 255, blue: 55 / 255, alpha: 1),
        dark: UIColor(red: 1, green: 211 / 255, blue: 84 / 255, alpha: 1)
    )

    static let coral = Color.adaptive(
        light: UIColor(red: 215 / 255, green: 82 / 255, blue: 67 / 255, alpha: 1),
        dark: UIColor(red: 1, green: 141 / 255, blue: 119 / 255, alpha: 1)
    )

    static let cloud = Color.adaptive(
        light: UIColor(red: 250 / 255, green: 249 / 255, blue: 245 / 255, alpha: 1),
        dark: UIColor(red: 222 / 255, green: 235 / 255, blue: 242 / 255, alpha: 1)
    )

    static let canvas = Color.adaptive(
        light: UIColor(red: 248 / 255, green: 249 / 255, blue: 247 / 255, alpha: 1),
        dark: UIColor(red: 11 / 255, green: 22 / 255, blue: 31 / 255, alpha: 1)
    )

    static let secondaryCanvas = Color.adaptive(
        light: UIColor(red: 235 / 255, green: 242 / 255, blue: 244 / 255, alpha: 1),
        dark: UIColor(red: 22 / 255, green: 39 / 255, blue: 51 / 255, alpha: 1)
    )

    static func configureUIKitAppearance() {
        UITabBar.appearance().unselectedItemTintColor = secondaryInkUIColor
    }

    private static let secondaryInkUIColor = UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 188 / 255, green: 204 / 255, blue: 214 / 255, alpha: 1)
        }
        return UIColor(red: 95 / 255, green: 102 / 255, blue: 108 / 255, alpha: 1)
    }
}

private extension Color {
    static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(
            uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark ? dark : light
            }
        )
    }
}
