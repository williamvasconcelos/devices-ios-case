import SwiftUI

/// Filter chip from the prototype ("Todos", "Favoritos"...). Selected: soft green background, green label.
public struct FilterChip: View {
    private let title: String
    private let isSelected: Bool
    private let action: () -> Void

    public init(_ title: String, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.isSelected = isSelected
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? Palette.primaryText : Palette.textPrimary)
                .padding(.horizontal, Spacing.m + 2)
                .padding(.vertical, Spacing.s)
                .frame(minHeight: 36)
                .background(Capsule().fill(isSelected ? Palette.primarySoft : Palette.surfaceStrong))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .frame(minHeight: 44) // touch target
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
        .animation(.easeOut(duration: 0.15), value: isSelected)
    }
}
