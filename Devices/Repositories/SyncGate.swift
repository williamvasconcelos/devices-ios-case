struct SyncOutcome: Sendable {
    var report: SyncReport
    /// Set when the outbox couldn't be fully sent (operations remain).
    var blockingError: DeviceError?
}

/// Makes concurrent sync requests (reconnect + pull to refresh) share one run instead of sending operations twice.
actor SyncGate {
    private var current: Task<SyncOutcome, Never>?

    func run(_ work: @escaping @Sendable () async -> SyncOutcome) async -> SyncOutcome {
        if let current {
            return await current.value
        }
        let task = Task { await work() }
        current = task
        let outcome = await task.value
        current = nil
        return outcome
    }
}
