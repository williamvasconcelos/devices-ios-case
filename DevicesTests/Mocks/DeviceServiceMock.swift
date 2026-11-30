@testable import Devices

/// Configurable server: each test sets what the endpoints return and checks the recorded calls.
actor DeviceServiceMock: DeviceServiceProtocol {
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
