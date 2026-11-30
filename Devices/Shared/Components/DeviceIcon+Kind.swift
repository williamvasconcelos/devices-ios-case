import DesignSystem

extension DeviceIcon {
    init(_ kind: DeviceKind) {
        self.init(kind == .video ? DeviceIconKind.video : .alarm)
    }
}
