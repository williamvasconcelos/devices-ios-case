@testable import Devices
import Foundation

/// Predictable ids: "id-1", "id-2", ...
final class IDGeneratorMock: IDGeneratorProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var counter = 0

    func makeID() -> String {
        lock.withLock {
            counter += 1
            return "id-\(counter)"
        }
    }
}
