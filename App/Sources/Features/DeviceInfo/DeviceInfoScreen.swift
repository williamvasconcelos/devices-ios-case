import DesignSystem
import Domain
import Presentation
import SwiftUI
import UIKit

/// "Informações": device data with copy buttons. Follows the database, so edits and favorite changes show live.
struct DeviceInfoScreen: View {
    private let container: AppContainer
    @StateObject private var viewModel: DeviceInfoViewModel
    @State private var isEditing = false
    @State private var deviceToDelete: Device?
    @Environment(\.dismiss) private var dismiss

    init(container: AppContainer, deviceID: String) {
        self.container = container
        _viewModel = StateObject(wrappedValue: container.makeInfoViewModel(deviceID: deviceID))
    }

    var body: some View {
        Group {
            if let device = viewModel.device {
                content(for: device)
            } else {
                ProgressView()
            }
        }
        .navigationTitle("Informações")
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.start() }
        .onChange(of: viewModel.wasRemoved) { removed in
            if removed {
                dismiss()
            }
        }
    }

    private func content(for device: Device) -> some View {
        List {
            Section { header(for: device) }
            Section("Dados") {
                ForEach(viewModel.rows) { row in
                    rowView(row)
                }
            }
            Section {
                Button(role: .destructive) { deviceToDelete = device } label: {
                    Label("Remover dispositivo", systemImage: "trash")
                }
                .foregroundStyle(Palette.error)
            }
        }
        .listStyle(.insetGrouped)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button { Task { await viewModel.toggleFavorite() } } label: {
                    Image(systemName: device.isFavorite ? "star.fill" : "star")
                }
                .accessibilityLabel(device.isFavorite ? "Desmarcar favorito" : "Marcar favorito")
                Button("Editar") { isEditing = true }
            }
        }
        .sheet(isPresented: $isEditing) {
            DeviceFormScreen(container: container, mode: .edit(device))
        }
        .deleteConfirmation(for: $deviceToDelete) { _ in
            Task { await viewModel.delete() }
        }
        .snackbarHost(container.snackbar)
    }

    private func header(for device: Device) -> some View {
        HStack(spacing: Spacing.m) {
            DeviceIcon(device.kind)
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.headline)
                    .foregroundStyle(Palette.textPrimary)
                Text(device.kind == .video ? "Câmera" : "Central de alarme")
                    .font(.footnote)
                    .foregroundStyle(Palette.textSecondary)
            }
        }
        .padding(.vertical, Spacing.xs)
        .accessibilityElement(children: .combine)
    }

    private func rowView(_ row: DeviceInfoViewModel.Row) -> some View {
        HStack {
            Text(row.label).foregroundStyle(Palette.textSecondary)
            Spacer(minLength: Spacing.m)
            Text(row.value)
                .foregroundStyle(Palette.textPrimary)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
            if row.isCopyable {
                Button {
                    UIPasteboard.general.string = row.value
                    viewModel.didCopy(row)
                } label: {
                    Image(systemName: "doc.on.doc").frame(width: 32, height: 32)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Copiar \(row.label)")
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
    #Preview("Câmera") {
        NavigationStack { DeviceInfoScreen(container: .preview(), deviceID: "v1") }
    }
#endif
