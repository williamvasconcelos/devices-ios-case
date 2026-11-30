/// What a sync of the outbox achieved.
struct SyncReport: Equatable, Sendable {
    /// Operations accepted by the server.
    var syncedCount = 0
    /// Names of devices whose change the server refused (e.g. duplicate serial). Those changes were discarded.
    var rejected: [String] = []
    /// Operations still waiting (the connection dropped again).
    var remainingCount = 0

    init(syncedCount: Int = 0, rejected: [String] = [], remainingCount: Int = 0) {
        self.syncedCount = syncedCount
        self.rejected = rejected
        self.remainingCount = remainingCount
    }

    var isEmpty: Bool {
        syncedCount == 0 && rejected.isEmpty
    }
}

/// Whether a write reached the server or was queued for later.
enum WriteResult: Equatable, Sendable {
    case synced
    case queued
}
