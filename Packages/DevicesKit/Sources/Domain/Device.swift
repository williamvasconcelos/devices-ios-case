/// The two device families served by the API. The kind is fixed once a device is created.
public enum DeviceKind: String, Sendable, CaseIterable, Codable {
    case video
    case alarm
}

/// A device as the app sees it: server data plus the local-only favorite flag.
public struct Device: Identifiable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var details: Details
    /// Local-only. Never sent to nor overwritten by the server.
    public var isFavorite: Bool
    /// A change made offline is waiting to be sent to the server.
    public var isPendingSync: Bool

    public init(id: String, name: String, details: Details, isFavorite: Bool = false, isPendingSync: Bool = false) {
        self.id = id
        self.name = name
        self.details = details
        self.isFavorite = isFavorite
        self.isPendingSync = isPendingSync
    }

    public var kind: DeviceKind {
        details.kind
    }

    /// Devices created offline get a temporary id until the server assigns the real one.
    public static let localIDPrefix = "local-"

    public var isLocalOnly: Bool {
        id.hasPrefix(Self.localIDPrefix)
    }

    /// Kind-specific fields. Each API resource has a different shape.
    public enum Details: Hashable, Sendable {
        case video(VideoInfo)
        case alarm(AlarmInfo)

        public var kind: DeviceKind {
            switch self {
            case .video: .video
            case .alarm: .alarm
            }
        }
    }
}

public struct VideoInfo: Hashable, Sendable {
    public var serial: String
    public var username: String
    public var password: String

    public init(serial: String, username: String, password: String) {
        self.serial = serial
        self.username = username
        self.password = password
    }
}

public struct AlarmInfo: Hashable, Sendable {
    /// Stored without separators, as the API expects (e.g. `A0B1C2D3E4F5`).
    public var macAddress: String
    public var password: String

    public init(macAddress: String, password: String) {
        self.macAddress = macAddress
        self.password = password
    }
}
