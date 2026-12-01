import SwiftUI

/// The style guide's outlined text field: label on the border, red border and message on error,
/// green border on focus, and an eye button for secure fields.
public struct OutlinedTextField: View {
    private let label: String
    @Binding private var text: String
    private let error: String?
    private let isSecure: Bool
    @State private var isRevealed = false
    @FocusState private var isFocused: Bool

    public init(_ label: String, text: Binding<String>, error: String? = nil, isSecure: Bool = false) {
        self.label = label
        _text = text
        self.error = error
        self.isSecure = isSecure
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.s) {
                field
                    .focused($isFocused)
                    .font(.body)
                    .foregroundStyle(Palette.textPrimary)
                    .frame(minHeight: 24)
                if isSecure {
                    Button {
                        isRevealed.toggle()
                    } label: {
                        Image(systemName: isRevealed ? "eye" : "eye.slash")
                            .foregroundStyle(Palette.textSecondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isRevealed ? "Ocultar senha" : "Mostrar senha")
                }
            }
            .padding(.leading, Spacing.l)
            .padding(.trailing, isSecure ? Spacing.xs : Spacing.l)
            .padding(.vertical, isSecure ? 2 : Spacing.m + 2)
            .overlay(alignment: .topLeading) { floatingLabel }
            .background(
                RoundedRectangle(cornerRadius: Radius.field)
                    .strokeBorder(borderColor, lineWidth: isFocused || error != nil ? 2 : 1)
            )
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }

            if let error {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.footnote)
                    .foregroundStyle(Palette.error)
                    .padding(.leading, Spacing.l)
                    .accessibilityLabel("Erro: \(error)")
            }
        }
        .padding(.top, Spacing.s)
        .animation(.easeOut(duration: 0.15), value: isFocused)
        .animation(.easeOut(duration: 0.15), value: error)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private var field: some View {
        if isSecure, !isRevealed {
            SecureField("", text: $text, prompt: placeholder)
                .accessibilityLabel(label)
        } else {
            TextField("", text: $text, prompt: placeholder)
                .accessibilityLabel(label)
        }
    }

    /// The label sits inside as a placeholder when empty and moves onto the border once there's text or focus.
    private var isFloating: Bool {
        isFocused || !text.isEmpty
    }

    /// With the field empty, this is the only visible label, so it needs text contrast (`textSecondary`, 5:1).
    private var placeholder: Text? {
        isFloating ? nil : Text(label).foregroundColor(Palette.textSecondary)
    }

    @ViewBuilder private var floatingLabel: some View {
        if isFloating {
            Text(label)
                .font(.caption)
                .foregroundStyle(error != nil ? Palette.error : isFocused ? Palette.primaryText : Palette.textSecondary)
                .padding(.horizontal, Spacing.xs)
                .background(Palette.background)
                .offset(x: Spacing.m, y: -9)
                .accessibilityHidden(true)
                .transition(.opacity)
        }
    }

    private var borderColor: Color {
        if error != nil {
            return Palette.error
        }
        return isFocused ? Palette.primary : Palette.buttonBorder
    }
}
