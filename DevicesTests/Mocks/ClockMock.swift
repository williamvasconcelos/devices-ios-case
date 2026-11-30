@testable import Devices
import Foundation

/// Time under the test's control: `sleep` returns at once (and is recorded), and `now()` moves one second
/// forward on every call, so dates are predictable and always in order.
final class ClockMock: ClockProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date
    private var recordedSleeps: [Duration] = []

    init(start: Date = Date(timeIntervalSince1970: 1_800_000_000)) {
        current = start
    }

    var sleeps: [Duration] {
        lock.withLock { recordedSleeps }
    }

    func now() -> Date {
        lock.withLock {
            current = current.addingTimeInterval(1)
            return current
        }
    }

    func sleep(for duration: Duration) async throws {
        lock.withLock { recordedSleeps.append(duration) }
    }
}
