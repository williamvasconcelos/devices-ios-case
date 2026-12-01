import DesignSystem
import SwiftUI

/// Card from the prototype: type icon, name, serial/MAC and a kebab button that opens the actions sheet.
/// Two buttons side by side (never one inside the other): the card opens the device's information, the kebab opens
/// its actions. Being buttons, both highlight when pressed, read as buttons in VoiceOver and take keyboard focus.
struct DeviceRowView: View {
    let device: Device
    let onOpen: () -> Void
    let onMore: () -> Void

    var body: some View {
        HStack(spacing: Spacing.m) {
            Button(action: onOpen) {
                HStack(spacing: Spacing.m) {
                    DeviceIcon(device.kind)
                    texts
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityText)
            .accessibilityHint("Mostra as informações do dispositivo")
            .accessibilityIdentifier("open-\(device.id)")

            Button(action: onMore) {
                Image(systemName: "ellipsis")
                    .rotationEffect(.degrees(90))
                    .foregroundStyle(Palette.textPrimary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Mais ações para \(device.name)")
            .accessibilityIdentifier("more-\(device.id)")
        }
        .padding(.leading, Spacing.m)
        .padding(.vertical, Spacing.s)
        .background(RoundedRectangle(cornerRadius: Radius.card).fill(Palette.surface))
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: Spacing.xs) {
                Text(device.name)
                    .font(.body)
                    .foregroundStyle(Palette.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if device.isFavorite {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(Palette.primary)
                        .accessibilityHidden(true)
                }
                if device.isPendingSync {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.caption)
                        .foregroundStyle(Palette.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            Text(device.subtitle)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Palette.textSecondary)
                .lineLimit(1)
        }
    }

    private var accessibilityText: String {
        let favorite = device.isFavorite ? ", favorito" : ""
        let pending = device.isPendingSync ? ", aguardando sincronização" : ""
        return "\(device.name), \(device.kind.title), \(device.subtitle)\(favorite)\(pending)"
    }
}
