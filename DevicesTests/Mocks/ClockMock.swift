@testable import Devices
import Foundation
import os

/// Time under the test's control: `sleep` returns at once (and is recorded), and `now()` moves one second
/// forward on every call, so dates are predictable and always in order.
final class ClockMock: ClockProtocol {
    private struct State {
        var now: Date
        var sleeps: [Duration] = []
    }

    private let state: OSAllocatedUnfairLock<State>

    init(start: Date = Date(timeIntervalSince1970: 1_800_000_000)) {
        state = OSAllocatedUnfairLock(initialState: State(now: start))
    }

    var sleeps: [Duration] {
        state.withLock { $0.sleeps }
    }

    func now() -> Date {
        state.withLock {
            $0.now = $0.now.addingTimeInterval(1)
            return $0.now
        }
    }

    func sleep(for duration: Duration) async throws {
        state.withLock { $0.sleeps.append(duration) }
    }
}
