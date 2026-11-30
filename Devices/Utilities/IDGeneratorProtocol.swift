import Foundation

/// Creates unique ids (temporary ids of devices created offline). Tests use a predictable sequence.
protocol IDGeneratorProtocol: Sendable {
    func makeID() -> String
}

struct UUIDGenerator: IDGeneratorProtocol {
    func makeID() -> String {
        UUID().uuidString
    }
}
