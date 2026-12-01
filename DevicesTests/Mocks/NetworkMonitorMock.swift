@testable import Devices
import os

/// Connectivity as a fixed script: sends `states` in order, then ends.
struct NetworkMonitorMock: NetworkMonitorProtocol {
    var states: [Bool]
    /// Called when the consumer asks for a value after the last one, which means it has finished handling every
    /// state. Lets a test wait for that moment instead of guessing.
    var onAllHandled: (@Sendable () -> Void)?

    init(_ states: Bool..., onAllHandled: (@Sendable () -> Void)? = nil) {
        self.states = states
        self.onAllHandled = onAllHandled
    }

    func updates() -> AsyncStream<Bool> {
        let remaining = OSAllocatedUnfairLock(initialState: states[...])
        let onAllHandled = onAllHandled
        return AsyncStream {
            if let next = remaining.withLock({ $0.popFirst() }) {
                return next
            }
            onAllHandled?()
            return nil
        }
    }
}
