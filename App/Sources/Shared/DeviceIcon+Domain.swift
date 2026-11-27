import DesignSystem
import Domain

extension DeviceIcon {
    init(_ kind: DeviceKind) {
        self.init(kind == .video ? DeviceIcon.Kind.video : .alarm)
    }
}
