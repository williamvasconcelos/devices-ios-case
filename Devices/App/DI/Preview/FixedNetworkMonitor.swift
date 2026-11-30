#if DEBUG

    /// Connectivity that never changes, for previews and UI tests.
    struct FixedNetworkMonitor: NetworkMonitorProtocol {
        let isOnline: Bool

        func updates() -> AsyncStream<Bool> {
            AsyncStream { $0.yield(isOnline) }
        }
    }
#endif
