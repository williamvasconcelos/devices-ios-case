/// A device as the app sees it: server data plus the local-only favorite flag.
struct Device: Identifiable, Hashable, Sendable {
    let id: String
    var name: String
    var details: DeviceDetails
    /// Local-only. Never sent to nor overwritten by the server.
    var isFavorite: Bool
    /// A change made offline is waiting to be sent to the server.
    var isPendingSync: Bool

    init(id: String, name: String, details: DeviceDetails, isFavorite: Bool = false, isPendingSync: Bool = false) {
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
}
