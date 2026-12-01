@testable import Devices

struct TimeoutError: Error {}

/// Reads the first value of a stream that matches `predicate`.
///
/// For values produced on another queue or task: Core Data emissions after a save (integration tests), or a signal
/// from a mock that work reached a given point. The timeout is a safety net against a hang (the test fails instead
/// of blocking the run), not a timing assumption: the value arrives as soon as the work gets there.
func firstValue<T: Sendable>(
    of stream: AsyncStream<T>, timeout: Duration = .seconds(3), where predicate: @escaping @Sendable (T) -> Bool = { _ in true }
) async throws -> T {
    try await withThrowingTaskGroup(of: T?.self) { group in
        group.addTask {
            for await value in stream where predicate(value) {
                return value
            }
            return nil
        }
        group.addTask {
            try await Task.sleep(for: timeout)
            throw TimeoutError()
        }
        defer { group.cancelAll() }
        // `next()` is `T??`: outer nil = no tasks left, inner nil = stream ended without a match.
        guard case let .some(.some(value)) = try await group.next() else { throw TimeoutError() }
        return value
    }
}
