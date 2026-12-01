import CoreGraphics
import DesignSystem

/// Sizes of the list screen that the flow hosting it also needs.
enum DeviceListLayout {
    /// Height of the fixed "Adicionar" button at the bottom of the list.
    static let addButtonHeight: CGFloat = 48
    /// Space the snackbar keeps free at the bottom of the list, so it shows above the "Adicionar" button
    /// (the button, its bottom padding and a gap).
    static let snackbarClearance: CGFloat = addButtonHeight + Spacing.s * 2
}
