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
    /// The work was cancelled before it finished (the screen that started it closed, or the app went to the
    /// background). Not a failure: it's never shown to the user.
    case cancelled
    case unknown
}

extension DeviceError {
    /// Any error as a `DeviceError`. The repository already throws only `DeviceError`; this covers cancellation and
    /// anything unexpected.
    init(_ error: any Error) {
        switch error {
        case let error as DeviceError: self = error
        case is CancellationError: self = .cancelled
        default: self = .unknown
        }
    }

    /// Errors that say nothing about the operation itself: retry later instead of discarding it.
    var isTransient: Bool {
        switch self {
        case .offline, .timeout, .server, .unauthorized, .missingConfiguration, .invalidResponse, .storage, .cancelled,
             .unknown: true
        case .conflict, .invalidData, .notFound: false
        }
    }

    /// The server answered but couldn't process the request. Sending the same change again tends to fail the same
    /// way, so these count toward the outbox retry limit. Connection problems don't: they say nothing about the
    /// change, and the queue simply waits for the connection.
    var countsTowardRetryLimit: Bool {
        switch self {
        case .server, .invalidResponse, .unknown: true
        default: false
        }
    }
}
