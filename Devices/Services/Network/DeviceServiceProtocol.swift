/// Server side of the repository: the device endpoints of the API.
/// `DeviceService` talks to the real API; tests use `DeviceServiceMock`.
protocol DeviceServiceProtocol: Sendable {
    func fetchDevices(kind: DeviceKind) async throws -> [Device]
    func create(_ draft: DeviceDraft) async throws -> Device
    func update(id: String, with draft: DeviceDraft) async throws -> Device
    func delete(id: String, kind: DeviceKind) async throws
}
