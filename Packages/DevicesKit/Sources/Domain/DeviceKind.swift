/// The two device families served by the API. The kind is fixed once a device is created.
public enum DeviceKind: String, Sendable, CaseIterable, Codable {
    case video
    case alarm
}
