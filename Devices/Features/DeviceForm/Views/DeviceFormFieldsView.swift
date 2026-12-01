import DesignSystem
import SwiftUI

/// The form's input fields for the current device kind, with per-field errors, keyboard setup and
/// "next field" focus. Kept apart from `DeviceFormView` (navigation bar, kind picker, saving) so the app's own
/// UI can be snapshot-tested without system controls, whose drawing changes between iOS versions.
struct DeviceFormFieldsView: View {
    @ObservedObject var viewModel: DeviceFormViewModel
    var focus: FocusState<DeviceField?>.Binding
    /// "Done" on the keyboard of the last field.
    let onSubmitLast: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            ForEach(viewModel.fields, id: \.self) { field in
                input(for: field)
            }
        }
    }

    @ViewBuilder private func input(for field: DeviceField) -> some View {
        let isLast = field == viewModel.fields.last
        let textField = switch field {
        case .name: OutlinedTextField("Nome", text: $viewModel.name, error: viewModel.errors[.name])
        case .serial: OutlinedTextField("Número de série", text: $viewModel.serial, error: viewModel.errors[.serial])
        case .username: OutlinedTextField("Usuário", text: $viewModel.username, error: viewModel.errors[.username])
        case .macAddress: OutlinedTextField("MAC Address", text: $viewModel.macAddress, error: viewModel.errors[.macAddress])
        case .password: OutlinedTextField("Senha", text: $viewModel.password, error: viewModel.errors[.password], isSecure: true)
        }
        textField
            .focused(focus, equals: field)
            .submitLabel(isLast ? .done : .next)
            .onSubmit { isLast ? onSubmitLast() : focusNext(after: field) }
            .textInputAutocapitalization(field == .name ? .sentences : field == .serial || field == .macAddress ? .characters :
                .never)
            .autocorrectionDisabled(field != .name)
            .keyboardType(keyboard(for: field))
            // No `.username`/`.password` content types: these are the device's credentials, not the user's account,
            // and those types make iOS offer to save them in the user's passwords.
            .textContentType(nil)
            .accessibilityIdentifier("field-\(field.rawValue)")
    }

    private func keyboard(for field: DeviceField) -> UIKeyboardType {
        switch field {
        case .password where viewModel.kind == .alarm: .numberPad // 4 or 6 digits
        case .serial, .macAddress, .username, .password: .asciiCapable
        case .name: .default
        }
    }

    private func focusNext(after field: DeviceField) {
        let fields = viewModel.fields
        guard let index = fields.firstIndex(of: field), index + 1 < fields.count else { return }
        focus.wrappedValue = fields[index + 1]
    }
}
