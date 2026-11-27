import DesignSystem
import Domain
import Presentation
import SwiftUI

/// Card from the prototype: type icon, name, serial/MAC and a kebab button that opens the actions sheet.
struct DeviceRow: View {
    let device: Device
    let onMore: () -> Void

    var body: some View {
        HStack(spacing: Spacing.m) {
            DeviceIcon(device.kind)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Spacing.xs) {
                    Text(device.name)
                        .font(.body)
                        .foregroundStyle(Palette.textPrimary)
                        .lineLimit(2)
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityText)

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

    private var accessibilityText: String {
        let kind = device.kind == .video ? "Câmera" : "Central de alarme"
        let favorite = device.isFavorite ? ", favorito" : ""
        let pending = device.isPendingSync ? ", aguardando sincronização" : ""
        return "\(device.name), \(kind), \(device.subtitle)\(favorite)\(pending)"
    }
}
