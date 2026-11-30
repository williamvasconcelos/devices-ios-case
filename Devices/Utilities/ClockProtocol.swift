import Foundation

/// Time as a dependency, so code that waits or stamps dates can be tested without real time passing.
protocol ClockProtocol: Sendable {
    func now() -> Date
    func sleep(for duration: Duration) async throws
}

struct SystemClock: ClockProtocol {
    func now() -> Date {
        Date()
    }

    func sleep(for duration: Duration) async throws {
        try await Task.sleep(for: duration)
    }
}
