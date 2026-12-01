import Foundation
import os

/// Talks to `/video-devices` and `/alarm-centrals`. Every error leaves as `DeviceError`.
struct DeviceService: DeviceServiceProtocol {
    private let configuration: APIConfiguration
    private let client: HTTPClientProtocol

    init(configuration: APIConfiguration, client: HTTPClientProtocol = HTTPClient()) {
        self.configuration = configuration
        self.client = client
    }

    func fetchDevices(kind: DeviceKind) async throws -> [Device] {
        let data = try await perform("GET", kind.path)
        return try decode {
            switch kind {
            case .video: try JSONDecoder().decode(ListResponse<VideoDeviceDTO>.self, from: data).data.map { try $0.toDomain() }
            case .alarm: try JSONDecoder().decode(ListResponse<AlarmCentralDTO>.self, from: data).data.map { try $0.toDomain() }
            }
        }
    }

    func create(_ draft: DeviceDraft) async throws -> Device {
        try await send("POST", draft.kind.path, draft: draft)
    }

    func update(id: String, with draft: DeviceDraft) async throws -> Device {
        try await send("PATCH", "\(draft.kind.path)/\(id)", draft: draft)
    }

    func delete(id: String, kind: DeviceKind) async throws {
        _ = try await perform("DELETE", "\(kind.path)/\(id)")
    }

    // MARK: - Private

    private func send(_ method: String, _ path: String, draft: DeviceDraft) async throws -> Device {
        let draft = draft.normalized()
        let body: Data = switch draft.details {
        case let .video(info): try JSONEncoder().encode(VideoDeviceDTO(info: info, name: draft.name))
        case let .alarm(info): try JSONEncoder().encode(AlarmCentralDTO(info: info, name: draft.name))
        }
        let data = try await perform(method, path, body: body)
        return try decode {
            switch draft.kind {
            case .video: try JSONDecoder().decode(VideoDeviceDTO.self, from: data).toDomain()
            case .alarm: try JSONDecoder().decode(AlarmCentralDTO.self, from: data).toDomain()
            }
        }
    }

    private func perform(_ method: String, _ path: String, body: Data? = nil) async throws -> Data {
        var request = URLRequest(url: configuration.baseURL.appending(path: path))
        request.httpMethod = method
        request.setValue("Bearer \(configuration.token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await client.send(request)
        } catch {
            let deviceError = DeviceErrorMapper.map(error)
            if deviceError != .cancelled {
                let reason = String(describing: deviceError)
                Logger.network.error("\(method, privacy: .public) \(path, privacy: .public) failed: \(reason, privacy: .public)")
            }
            throw deviceError
        }
        guard (200 ..< 300).contains(response.statusCode) else {
            // Method, path and status only: never the token (header) or the body (it may carry passwords).
            Logger.network.error("\(method, privacy: .public) \(path, privacy: .public) returned \(response.statusCode)")
            throw DeviceErrorMapper.map(statusCode: response.statusCode, body: data)
        }
        return data
    }

    private func decode<T>(_ work: () throws -> T) throws -> T {
        do { return try work() } catch { throw DeviceErrorMapper.map(error) }
    }
}
