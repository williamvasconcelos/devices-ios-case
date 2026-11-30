@testable import Devices

/// Records every message instead of showing it, so tests check exactly what the user would read.
@MainActor
final class SnackbarServiceMock: SnackbarServiceProtocol {
    enum Message: Equatable {
        case success(String)
        case error(String)
    }

    private(set) var messages: [Message] = []

    var last: Message? {
        messages.last
    }

    func success(_ text: String) {
        messages.append(.success(text))
    }

    func error(_ text: String) {
        messages.append(.error(text))
    }
}
