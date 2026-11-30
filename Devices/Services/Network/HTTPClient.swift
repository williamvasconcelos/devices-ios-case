import Foundation

struct HTTPClient: HTTPClientProtocol {
    private let session: URLSession

    init(session: URLSession = .devicesAPI) {
        self.session = session
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw DeviceErrorMapper.Invalid.response }
        return (data, http)
    }
}

extension URLSession {
    /// Short timeouts so the UI can say "timeout" instead of spinning; no URL cache (the database is the cache).
    static let devicesAPI: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.waitsForConnectivity = false
        return URLSession(configuration: configuration)
    }()
}
