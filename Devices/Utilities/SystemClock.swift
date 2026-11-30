import Foundation

// The real clock.

struct SystemClock: ClockProtocol {
    func now() -> Date {
        Date()
    }

    func sleep(for duration: Duration) async throws {
        try await Task.sleep(for: duration)
    }
}
