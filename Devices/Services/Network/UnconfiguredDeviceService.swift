/// Used when the build has no token: every server call fails with a clear error, local data still works.
struct UnconfiguredDeviceService: DeviceServiceProtocol {
    func fetchDevices(kind _: DeviceKind) async throws -> [Device] {
        throw DeviceError.missingConfiguration
    }

    func create(_: DeviceDraft) async throws -> Device {
        throw DeviceError.missingConfiguration
    }

    func update(id _: String, with _: DeviceDraft) async throws -> Device {
        throw DeviceError.missingConfiguration
    }

    func delete(id _: String, kind _: DeviceKind) async throws {
        throw DeviceError.missingConfiguration
    }
}
