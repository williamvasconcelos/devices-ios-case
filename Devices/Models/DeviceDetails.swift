/// Kind-specific fields. Each API resource has a different shape.
enum DeviceDetails: Hashable, Sendable {
    case video(VideoInfo)
    case alarm(AlarmInfo)

    var kind: DeviceKind {
        switch self {
        case .video: .video
        case .alarm: .alarm
        }
    }

    /// What the API keeps unique for each kind: the serial number of a camera or the MAC address of an alarm
    /// central (normalized), so two values point to the same hardware when these match.
    var hardwareID: String {
        switch self {
        case let .video(info): info.serial.trimmed
        case let .alarm(info): MACAddress.normalize(info.macAddress)
        }
    }
}
