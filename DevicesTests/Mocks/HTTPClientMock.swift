@testable import Devices
import Foundation
import Testing

/// Replies with queued responses, in order, and records every request.
actor HTTPClientMock: HTTPClientProtocol {
    private var replies: [HTTPClientMockReply]
    private(set) var requests: [URLRequest] = []

    init(_ replies: HTTPClientMockReply...) {
        self.replies = replies
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        guard !replies.isEmpty else {
            // Fails this test only (a crash would stop the whole run) and makes the call fail too.
            Issue.record("HTTPClientMock: no reply queued for \(request.httpMethod ?? "?") \(request.url?.path ?? "?")")
            throw URLError(.resourceUnavailable)
        }
        switch replies.removeFirst() {
        case let .status(code, body):
            let url = try #require(request.url)
            let response = try #require(HTTPURLResponse(url: url, statusCode: code, httpVersion: nil, headerFields: nil))
            return (Data(body.utf8), response)
        case let .failure(code):
            throw URLError(code)
        }
    }
}
