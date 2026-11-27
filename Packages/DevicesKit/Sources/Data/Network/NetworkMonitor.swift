import Domain
import Network

/// `NWPathMonitor` wrapper: emits the current state, then every change (deduplicated).
public final class NetworkMonitor: NetworkMonitoring {
    public init() {}

    public func updates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            let monitor = NWPathMonitor()
            let queue = DispatchQueue(label: "NetworkMonitor")
            let last = LastValue()
            monitor.pathUpdateHandler = { path in
                let isOnline = path.status == .satisfied
                if last.swap(isOnline) != isOnline {
                    continuation.yield(isOnline)
                }
            }
            continuation.onTermination = { _ in monitor.cancel() }
            monitor.start(queue: queue)
        }
    }
}

/// Only touched from the monitor's serial queue.
private final class LastValue: @unchecked Sendable {
    private var value: Bool?
    func swap(_ new: Bool) -> Bool? {
        defer { value = new }
        return value
    }
}
