import Foundation

/// Turns transport errors and HTTP statuses into `DeviceError`, the only error type the UI deals with.
enum DeviceErrorMapper {
    static func map(_ error: Error) -> DeviceError {
        switch error {
        case let error as DeviceError: return error
        case is CancellationError: return .cancelled
        case is InvalidResponseError, is DecodingError: return .invalidResponse
        case let error as URLError: return map(error)
        default: return .unknown
        }
    }

    static func map(_ error: URLError) -> DeviceError {
        switch error.code {
        case .timedOut: .timeout
        // Lost mid-request: the server may have received it, so it's "outcome unknown" (like a timeout), never queued.
        case .networkConnectionLost: .timeout
        case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost,
             .dnsLookupFailed, .internationalRoamingOff, .dataNotAllowed:
            .offline
        case .userAuthenticationRequired: .unauthorized
        // The task that made the request was cancelled (e.g. the screen closed): not an error.
        case .cancelled: .cancelled
        default: .unknown
        }
    }

    static func map(statusCode: Int, body: Data) -> DeviceError {
        let messages = (try? JSONDecoder().decode(APIErrorDTO.self, from: body))?.messages ?? []
        return switch statusCode {
        case 400, 422: .invalidData(messages)
        case 401, 403: .unauthorized
        case 404: .notFound
        case 408: .timeout
        case 409: .conflict
        default: .server(statusCode: statusCode)
        }
    }
}
