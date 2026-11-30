@testable import Devices

/// Connectivity as a fixed script: sends `states` in order, then ends.
struct NetworkMonitorMock: NetworkMonitorProtocol {
    var states: [Bool]

    init(_ states: Bool...) {
        self.states = states
    }

    func updates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            states.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }
}
