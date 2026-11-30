import SwiftUI

/// Dark bar at the bottom of the screen for operation feedback (iOS has no native snackbar).
public struct SnackbarView: View {
    private let message: String
    private let isError: Bool

    public init(message: String, isError: Bool) {
        self.message = message
        self.isError = isError
    }

    public var body: some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? Palette.error : Palette.primary)
                .accessibilityHidden(true)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Palette.snackbarText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.m + 2)
        .background(RoundedRectangle(cornerRadius: Radius.field).fill(Palette.snackbarBackground))
        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
        .padding(.horizontal, Spacing.l)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isError ? "Erro: \(message)" : message)
    }
}
