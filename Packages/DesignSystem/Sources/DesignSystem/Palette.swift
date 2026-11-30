import SwiftUI

/// Color tokens from the style guide (light) plus a derived dark theme (the guide has none).
///
/// Accessibility: the brand green `#00B26B` (2.8:1 on white) and the guide's grey `#9DB3BD` (2.2:1) are below the
/// 4.5:1 text contrast minimum. They stay for fills, icons, borders and placeholders; text that must be read uses
/// `primaryText` (`#007A4A`, 5.4:1) and `textSecondary` (`#5F7379`, 5:1).
public enum Palette {
    /// Brand green: selected states, icons, focus borders, filled buttons.
    public static let primary = Color(light: 0x00B26B, dark: 0x2ECC8A)
    /// Green for text and text buttons ("Salvar", selected chip label).
    public static let primaryText = Color(light: 0x007A4A, dark: 0x7FE0B5)
    /// Selected chip background, soft highlights.
    public static let primarySoft = Color(light: 0xD6F2E7, dark: 0x0F3D2B)

    public static let textPrimary = Color(light: 0x253B40, dark: 0xE8EEF0)
    public static let textSecondary = Color(light: 0x5F7379, dark: 0x9DB3BD)
    /// Placeholders and decorative icons only.
    public static let textTertiary = Color(light: 0x9DB3BD, dark: 0x6B7E86)

    public static let background = Color(light: 0xFFFFFF, dark: 0x121417)
    /// Cards, lists, sheets.
    public static let surface = Color(light: 0xFAFAFA, dark: 0x1C1F22)
    /// Chips, search field, subtle fills.
    public static let surfaceStrong = Color(light: 0xF1F1F1, dark: 0x2A2E32)
    public static let border = Color(light: 0xDEDFE0, dark: 0x3A3F44)
    public static let buttonBorder = Color(light: 0xBEC2C4, dark: 0x50565C)

    public static let error = Color(light: 0xD72736, dark: 0xFF6B6B)
    public static let snackbarBackground = Color(light: 0x1A1B1D, dark: 0xE8EEF0)
    public static let snackbarText = Color(light: 0xF5EFF7, dark: 0x1A1B1D)
}

extension Color {
    /// A color that follows the system appearance.
    init(light: UInt32, dark: UInt32) {
        #if canImport(UIKit)
            self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
        #else
            self.init(nsColor: NSColor(name: nil) { appearance in
                appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(hex: dark) : NSColor(hex: light)
            })
        #endif
    }
}

#if canImport(UIKit)
    import UIKit

    private extension UIColor {
        convenience init(hex: UInt32) {
            self.init(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        }
    }
#else
    import AppKit

    private extension NSColor {
        convenience init(hex: UInt32) {
            self.init(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        }
    }
#endif
