import Domain

/// Local side of the repository: the single source of truth the UI reads from.
public protocol DevicesLocalDataSource: Sendable {
    /// Emits the current devices (favorites applied, sorted by name) and again after every save.
    func devicesStream() -> AsyncStream<[Device]>
    func device(id: String) async throws -> Device?
    /// Makes the stored devices of `kind` match `remote`: inserts new ones, updates existing ones, deletes the rest.
    /// Devices of the other kind and all favorites of surviving devices are left untouched.
    func replaceDevices(ofKind kind: DeviceKind, with remote: [Device]) async throws
    func upsert(_ device: Device) async throws
    /// Deletes the device and its favorite mark.
    func deleteDevice(id: String) async throws
    func setFavorite(_ isFavorite: Bool, deviceID: String) async throws
}
