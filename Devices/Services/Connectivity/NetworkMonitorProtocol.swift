/// Reports connectivity changes. `true` means a network path is available.
/// `NetworkMonitor` wraps `NWPathMonitor`; tests use `NetworkMonitorMock`.
protocol NetworkMonitorProtocol: Sendable {
    func updates() -> AsyncStream<Bool>
}
