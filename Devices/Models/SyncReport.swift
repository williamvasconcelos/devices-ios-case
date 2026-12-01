/// What a sync of the outbox achieved.
struct SyncReport: Equatable, Sendable {
    /// Operations accepted by the server.
    var syncedCount = 0
    /// Names of devices whose change was discarded: refused by the server (e.g. duplicate serial), or dropped after
    /// failing too many times.
    var rejected: [String] = []
}
