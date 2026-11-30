@testable import Devices
import Foundation

/// Replies with queued responses, in order, and records every request.
actor HTTPClientMock: HTTPClientProtocol {
    private var replies: [HTTPClientMockReply]
    private(set) var requests: [URLRequest] = []

    init(_ replies: HTTPClientMockReply...) {
        self.replies = replies
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        guard !replies.isEmpty else { fatalError("HTTPClientMock: no reply queued for \(request)") }
        switch replies.removeFirst() {
        case let .status(code, body):
            // swiftlint:disable:next force_unwrapping
            let response = HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!
            return (Data(body.utf8), response)
        case let .failure(code):
            throw URLError(code)
        }
    }
}
