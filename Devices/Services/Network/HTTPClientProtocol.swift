import Foundation

/// The one thing the API layer needs from the network. Tests use `HTTPClientMock`.
protocol HTTPClientProtocol: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}
