import SwiftUI

/// Device type icon used in cards and the information screen.
public struct DeviceIcon: View {
    public enum Kind { case video, alarm }
    private let kind: Kind

    public init(_ kind: Kind) {
        self.kind = kind
    }

    public var body: some View {
        Image(systemName: kind == .video ? "video" : "light.beacon.max")
            .font(.body)
            .foregroundStyle(Palette.textPrimary)
            .frame(width: 40, height: 40)
            .background(Circle().fill(Palette.surfaceStrong))
            .accessibilityHidden(true)
    }
}
