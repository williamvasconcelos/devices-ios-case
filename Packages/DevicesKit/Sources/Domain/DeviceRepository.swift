/// The single entry point the UI uses for devices.
///
/// Reads always come from the local database (single source of truth). Server calls update the
/// database, and the database change reaches every observer through `devicesStream()`.
/// Methods throw `DeviceError`.
public protocol DeviceRepository: Sendable {
    /// Emits the current devices right away, then again after every local change.
    func devicesStream() -> AsyncStream<[Device]>
    /// Emits the device with this id whenever it changes, or `nil` once it no longer exists.
    func deviceStream(id: String) -> AsyncStream<Device?>
    /// Fetches both device lists from the server and syncs the local database. Favorites are preserved.
    func refresh() async throws
    func create(_ draft: DeviceDraft) async throws -> Device
    func update(id: String, with draft: DeviceDraft) async throws -> Device
    func delete(_ device: Device) async throws
    /// Local only: never calls the server.
    func setFavorite(_ isFavorite: Bool, deviceID: String) async throws
}
