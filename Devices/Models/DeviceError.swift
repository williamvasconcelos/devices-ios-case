/// Every failure the data layer reports, already translated from transport and HTTP details.
enum DeviceError: Error, Equatable, Sendable {
    /// No connection. Local data is still shown.
    case offline
    case timeout
    /// 401/403: the token is invalid or expired.
    case unauthorized
    /// No token in the build (Secrets.xcconfig missing).
    case missingConfiguration
    case notFound
    /// 409: serial number or MAC address already used by another device.
    case conflict
    /// 400: the server rejected the data. Carries the server messages when available.
    case invalidData([String])
    /// 5xx or an unexpected status code.
    case server(statusCode: Int)
    /// The response could not be decoded.
    case invalidResponse
    /// The local database failed to read or write.
    case storage
    case unknown
}

extension DeviceError {
    /// Errors that say nothing about the operation itself: retry later instead of discarding it.
    var isTransient: Bool {
        switch self {
        case .offline, .timeout, .server, .unauthorized, .missingConfiguration, .invalidResponse, .storage, .unknown: true
        case .conflict, .invalidData, .notFound: false
        }
    }
}
