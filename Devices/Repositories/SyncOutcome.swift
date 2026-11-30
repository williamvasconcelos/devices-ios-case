/// Result of one outbox run: the report plus the error that stopped it, if any.
struct SyncOutcome: Sendable {
    var report: SyncReport
    /// Set when the outbox couldn't be fully sent (operations remain).
    var blockingError: DeviceError?
}
