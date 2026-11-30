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
}
