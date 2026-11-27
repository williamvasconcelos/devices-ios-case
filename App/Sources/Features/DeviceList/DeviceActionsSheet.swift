import DesignSystem
import Domain
import SwiftUI

/// The prototype's bottom sheet: Informações, Editar, Marcar/Desmarcar favorito, Remover.
struct DeviceActionsSheet: View {
    enum Action { case info, edit, toggleFavorite, delete }

    let device: Device
    let onSelect: (Action) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text(device.name)
                .font(.headline)
                .foregroundStyle(Palette.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.top, Spacing.xl)
                .padding(.bottom, Spacing.m)
                .padding(.horizontal, Spacing.l)
                .accessibilityAddTraits(.isHeader)

            row("Informações", systemImage: "info.circle", action: .info)
            row("Editar dispositivo", systemImage: "square.and.pencil", action: .edit)
            row(
                device.isFavorite ? "Desmarcar favorito" : "Marcar favorito",
                systemImage: device.isFavorite ? "star.slash" : "star",
                action: .toggleFavorite
            )
            Divider().padding(.horizontal, Spacing.l)
            row("Remover dispositivo", systemImage: "trash", action: .delete, isDestructive: true)
        }
        .padding(.bottom, Spacing.l)
        .frame(maxWidth: .infinity)
        .background(Palette.background)
    }

    private func row(_ title: String, systemImage: String, action: Action, isDestructive: Bool = false) -> some View {
        Button { onSelect(action) } label: {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage).frame(width: 28)
            }
            .font(.body)
            .foregroundStyle(isDestructive ? Palette.error : Palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .padding(.horizontal, Spacing.l)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("action-\(title)")
    }
}
