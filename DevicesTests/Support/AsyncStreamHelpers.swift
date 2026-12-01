@testable import Devices

struct TimeoutError: Error {}

/// Reads the first value of a Core Data stream that matches `predicate`.
///
/// Only the database integration tests use this: the store emits after a save on its own background queue, so
/// the test has to wait for that emission. The timeout is a safety net against a hang (the test fails instead of
/// blocking the run), not a timing assumption: the value arrives as soon as the save completes. It is generous on
/// purpose: on a loaded CI runner, with the whole suite running in parallel, 3 seconds proved too short.
func firstValue<T: Sendable>(
    of stream: AsyncStream<T>, timeout: Duration = .seconds(30), where predicate: @escaping @Sendable (T) -> Bool = { _ in true }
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
