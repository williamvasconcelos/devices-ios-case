import Foundation

// A reply queued in `HTTPClientMock`: an HTTP status with body, or a transport error.

enum HTTPClientMockReply: Sendable {
    case status(Int, String)
    case failure(URLError.Code)
}
