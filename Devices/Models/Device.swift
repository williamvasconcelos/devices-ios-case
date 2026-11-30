/// The two device families served by the API. The kind is fixed once a device is created.
enum DeviceKind: String, Sendable, CaseIterable, Codable {
    case video
    case alarm
}

/// A device as the app sees it: server data plus the local-only favorite flag.
struct Device: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var details: Details
    /// Local-only. Never sent to nor overwritten by the server.
    var isFavorite: Bool
    /// A change made offline is waiting to be sent to the server.
    var isPendingSync: Bool

    init(id: String, name: String, details: Details, isFavorite: Bool = false, isPendingSync: Bool = false) {
        self.id = id
        self.name = name
        self.details = details
        self.isFavorite = isFavorite
        self.isPendingSync = isPendingSync
    }

    var kind: DeviceKind {
        details.kind
    }

    /// Devices created offline get a temporary id until the server assigns the real one.
    static let localIDPrefix = "local-"

    var isLocalOnly: Bool {
        id.hasPrefix(Self.localIDPrefix)
    }

    /// Kind-specific fields. Each API resource has a different shape.
    enum Details: Hashable, Sendable {
        case video(VideoInfo)
        case alarm(AlarmInfo)

        var kind: DeviceKind {
            switch self {
            case .video: .video
            case .alarm: .alarm
            }
        }
    }
}

struct VideoInfo: Hashable, Sendable {
    var serial: String
    var username: String
    var password: String
}

struct AlarmInfo: Hashable, Sendable {
    /// Stored without separators, as the API expects (e.g. `A0B1C2D3E4F5`).
    var macAddress: String
    var password: String
}
