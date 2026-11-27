import DesignSystem
import Domain
import Presentation
import SwiftUI

/// "Novo dispositivo" / "Editar dispositivo". Modal with Cancel (X) and Save, as in the prototype and on iOS.
struct DeviceFormScreen: View {
    private let snackbar: SnackbarCenter
    @StateObject private var viewModel: DeviceFormViewModel
    @FocusState private var focus: DeviceField?
    @Environment(\.dismiss) private var dismiss

    init(container: AppContainer, mode: DeviceFormViewModel.Mode) {
        snackbar = container.snackbar
        _viewModel = StateObject(wrappedValue: container.makeFormViewModel(mode))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    if viewModel.canChangeKind {
                        kindPicker
                    }
                    ForEach(viewModel.fields, id: \.self) { field in
                        input(for: field)
                    }
                }
                .padding(Spacing.l)
                .animation(.default, value: viewModel.kind)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Palette.background)
            .navigationTitle(viewModel.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Cancelar")
                        .tint(Palette.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isSaving {
                        ProgressView()
                    } else {
                        Button("Salvar", action: save)
                            .fontWeight(.semibold)
                            .accessibilityIdentifier("save")
                    }
                }
            }
        }
        .tint(Palette.primaryText)
        .interactiveDismissDisabled(viewModel.isSaving)
        .disabled(viewModel.isSaving)
        .snackbarHost(snackbar) // errors keep the form open, so they must show above it
    }

    private var kindPicker: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Tipo de dispositivo")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.textPrimary)
            Picker("Tipo de dispositivo", selection: $viewModel.kind) {
                Text("Alarme").tag(DeviceKind.alarm)
                Text("Vídeo").tag(DeviceKind.video)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("kind-picker")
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
            .focused($focus, equals: field)
            .submitLabel(isLast ? .done : .next)
            .onSubmit { isLast ? save() : focusNext(after: field) }
            .textInputAutocapitalization(field == .name ? .sentences : field == .serial || field == .macAddress ? .characters :
                .never)
            .autocorrectionDisabled(field != .name)
            .keyboardType(keyboard(for: field))
            .textContentType(field == .username ? .username : field == .password ? .password : nil)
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
        focus = fields[index + 1]
    }

    private func save() {
        focus = nil
        Task {
            if await viewModel.save() {
                dismiss()
            } else if let first = viewModel.fields.first(where: { viewModel.errors[$0] != nil }) {
                focus = first // take the user to the first problem
            }
        }
    }
}

#if DEBUG
    #Preview("Novo") { DeviceFormScreen(container: .preview(), mode: .create) }
    #Preview("Editar alarme") { DeviceFormScreen(container: .preview(), mode: .edit(SampleData.devices[0])) }
#endif
