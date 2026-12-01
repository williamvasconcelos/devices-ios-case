/// Result of a sync: what happened to the queued offline changes, plus the error that stopped the sync, if any.
/// A sync can partly succeed (some changes sent, then the connection dropped), so the report is kept either way.
struct SyncOutcome: Equatable, Sendable {
    var report: SyncReport
    /// Why the sync didn't finish: the outbox couldn't be fully sent, or a list couldn't be fetched.
    var error: DeviceError?

    init(report: SyncReport = SyncReport(), error: DeviceError? = nil) {
        self.report = report
        self.error = error
    }
}
