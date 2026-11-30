import Foundation

// Random UUIDs.

struct UUIDGenerator: IDGeneratorProtocol {
    func makeID() -> String {
        UUID().uuidString
    }
}
