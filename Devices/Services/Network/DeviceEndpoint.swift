/// API paths. Each device kind is a separate resource.
extension DeviceKind {
    var path: String {
        switch self {
        case .video: "video-devices"
        case .alarm: "alarm-centrals"
        }
    }
}
