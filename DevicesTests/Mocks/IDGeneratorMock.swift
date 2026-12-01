@testable import Devices
import os

/// Predictable ids: "id-1", "id-2", ...
final class IDGeneratorMock: IDGeneratorProtocol {
    private let counter = OSAllocatedUnfairLock(initialState: 0)

    func makeID() -> String {
        counter.withLock {
            $0 += 1
            return "id-\($0)"
        }
    }
}
