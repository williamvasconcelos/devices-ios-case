import DesignSystem
import SwiftUI

/// "Novo dispositivo" / "Editar dispositivo". Modal with Cancel (X) and Save, as in the prototype and on iOS.
struct DeviceFormView: View {
    @StateObject private var viewModel: DeviceFormViewModel
    @Injected(\.snackbarPresenter) private var snackbar
    @FocusState private var focus: DeviceField?
    @Environment(\.dismiss) private var dismiss

    init(mode: DeviceFormMode) {
        _viewModel = StateObject(wrappedValue: DeviceFormViewModel(mode: mode))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    if viewModel.canChangeKind {
                        kindPicker
                    }
                    DeviceFormFieldsView(viewModel: viewModel, focus: $focus, onSubmitLast: save)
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
                ForEach([DeviceKind.alarm, .video], id: \.self) { kind in // the prototype's order
                    Text(kind.title).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("kind-picker")
        }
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
    #Preview("Novo") { PreviewWithDependencies(.preview()) { DeviceFormView(mode: .create) } }
    #Preview("Editar alarme") {
        PreviewWithDependencies(.preview()) { DeviceFormView(mode: .edit(SampleData.devices[0])) }
    }
#endif
