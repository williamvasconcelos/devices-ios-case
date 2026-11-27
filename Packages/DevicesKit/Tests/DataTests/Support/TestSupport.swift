@testable import Data
import Domain
import Foundation

// MARK: - Fixtures

enum Fixture {
    static let camera = Device(
        id: "v1", name: "Câmera Garagem", details: .video(VideoInfo(serial: "ABCDE12345678", username: "admin", password: "1234"))
    )
    static let camera2 = Device(
        id: "v2", name: "Câmera Sala", details: .video(VideoInfo(serial: "ZZZ999", username: "root", password: "abcd"))
    )
    static let alarm = Device(
        id: "a1", name: "Central Casa", details: .alarm(AlarmInfo(macAddress: "A0B1C2D3E4F5", password: "123456"))
    )

    static let videoDraft = DeviceDraft(
        name: "Nova câmera",
        details: .video(VideoInfo(serial: "S1", username: "u", password: "p"))
    )
    static let alarmDraft = DeviceDraft(
        name: "Nova central",
        details: .alarm(AlarmInfo(macAddress: "a0:b1:c2:d3:e4:f5", password: "1234"))
    )

    static let config = APIConfiguration(
        baseURL: URL(string: "http://api.test:37025")!,
        token: "test-token"
    )
}

// MARK: - HTTP stub

actor StubHTTPClient: HTTPClient {
    enum Reply: Sendable {
        case status(Int, String)
        case failure(URLError.Code)
    }

    private var replies: [Reply]
    private(set) var requests: [URLRequest] = []

    init(_ replies: Reply...) {
        self.replies = replies
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        guard !replies.isEmpty else { fatalError("StubHTTPClient: no reply queued for \(request)") }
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

// MARK: - Remote fake

actor FakeRemote: DevicesRemoteDataSource {
    var lists: [DeviceKind: Result<[Device], DeviceError>] = [.video: .success([]), .alarm: .success([])]
    var createResult: Result<Device, DeviceError> = .failure(.unknown)
    var updateResult: Result<Device, DeviceError> = .failure(.unknown)
    var deleteError: DeviceError?
    private(set) var calls: [String] = []

    func set(_ kind: DeviceKind, _ result: Result<[Device], DeviceError>) {
        lists[kind] = result
    }

    func setCreate(_ result: Result<Device, DeviceError>) {
        createResult = result
    }

    func setUpdate(_ result: Result<Device, DeviceError>) {
        updateResult = result
    }

    func setDeleteError(_ error: DeviceError?) {
        deleteError = error
    }

    func fetchDevices(kind: DeviceKind) async throws -> [Device] {
        calls.append("fetch \(kind)")
        return try lists[kind, default: .success([])].get()
    }

    func create(_ draft: DeviceDraft) async throws -> Device {
        calls.append("create \(draft.name)")
        return try createResult.get()
    }

    func update(id: String, with _: DeviceDraft) async throws -> Device {
        calls.append("update \(id)")
        return try updateResult.get()
    }

    func delete(id: String, kind _: DeviceKind) async throws {
        calls.append("delete \(id)")
        if let deleteError {
            throw deleteError
        }
    }
}

// MARK: - Async helpers

struct TimeoutError: Error {}

/// Returns the first value of `stream` matching `predicate`, or throws after `timeout`.
func firstValue<T: Sendable>(
    of stream: AsyncStream<T>, timeout: Duration = .seconds(3), where predicate: @escaping @Sendable (T) -> Bool = { _ in true }
) async throws -> T {
    try await withThrowingTaskGroup(of: T?.self) { group in
        group.addTask {
            for await value in stream where predicate(value) {
                return value
            }
            return nil
        }
        group.addTask {
            try await Task.sleep(for: timeout)
            throw TimeoutError()
        }
        defer { group.cancelAll() }
        // `next()` is `T??`: outer nil = no tasks left, inner nil = stream ended without a match.
        guard case let .some(.some(value)) = try await group.next() else { throw TimeoutError() }
        return value
    }
}
