import Domain
import Foundation

/// Server side of the repository. One implementation talks to the API; tests use fakes.
public protocol DevicesRemoteDataSource: Sendable {
    func fetchDevices(kind: DeviceKind) async throws -> [Device]
    func create(_ draft: DeviceDraft) async throws -> Device
    func update(id: String, with draft: DeviceDraft) async throws -> Device
    func delete(id: String, kind: DeviceKind) async throws
}

/// Talks to `/video-devices` and `/alarm-centrals`. Every error leaves as `DeviceError`.
public struct DevicesAPI: DevicesRemoteDataSource {
    private let configuration: APIConfiguration
    private let client: HTTPClient

    public init(configuration: APIConfiguration, client: HTTPClient = URLSessionHTTPClient()) {
        self.configuration = configuration
        self.client = client
    }

    public func fetchDevices(kind: DeviceKind) async throws -> [Device] {
        let data = try await perform("GET", kind.path)
        return try decode {
            switch kind {
            case .video: try JSONDecoder().decode(ListResponse<VideoDeviceDTO>.self, from: data).data.map { try $0.toDomain() }
            case .alarm: try JSONDecoder().decode(ListResponse<AlarmCentralDTO>.self, from: data).data.map { try $0.toDomain() }
            }
        }
    }

    public func create(_ draft: DeviceDraft) async throws -> Device {
        try await send("POST", draft.kind.path, draft: draft)
    }

    public func update(id: String, with draft: DeviceDraft) async throws -> Device {
        try await send("PATCH", "\(draft.kind.path)/\(id)", draft: draft)
    }

    public func delete(id: String, kind: DeviceKind) async throws {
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
            throw DeviceErrorMapper.map(error)
        }
        guard (200 ..< 300).contains(response.statusCode) else {
            throw DeviceErrorMapper.map(statusCode: response.statusCode, body: data)
        }
        return data
    }

    private func decode<T>(_ work: () throws -> T) throws -> T {
        do { return try work() } catch { throw DeviceErrorMapper.map(error) }
    }
}

/// Used when the build has no token: every server call fails with a clear error, local data still works.
public struct UnconfiguredRemoteDataSource: DevicesRemoteDataSource {
    public init() {}
    public func fetchDevices(kind _: DeviceKind) async throws -> [Device] {
        throw DeviceError.missingConfiguration
    }

    public func create(_: DeviceDraft) async throws -> Device {
        throw DeviceError.missingConfiguration
    }

    public func update(id _: String, with _: DeviceDraft) async throws -> Device {
        throw DeviceError.missingConfiguration
    }

    public func delete(id _: String, kind _: DeviceKind) async throws {
        throw DeviceError.missingConfiguration
    }
}

extension DeviceKind {
    var path: String {
        switch self {
        case .video: "video-devices"
        case .alarm: "alarm-centrals"
        }
    }
}
