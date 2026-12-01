/// The single entry point the UI uses for devices.
///
/// Reads always come from the local database (single source of truth). Server calls update the
/// database, and the database change reaches every observer through `devicesStream()`.
/// Methods throw `DeviceError`.
protocol DeviceRepositoryProtocol: Sendable {
    /// Emits the current devices right away, then again after every local change.
    func devicesStream() -> AsyncStream<[Device]>
    /// Emits the device with this id whenever it changes, or `nil` when it doesn't exist (removed, or never
    /// stored). A device created offline is followed under its server id once it syncs.
    func deviceStream(id: String) -> AsyncStream<Device?>
    /// Sends queued offline changes, then fetches both device lists and syncs the local database.
    /// Favorites are preserved. Never throws: the result says what happened to the queued changes and, if the
    /// sync stopped, why. Both matter at once (e.g. a change was refused, then the connection dropped).
    func refresh() async -> SyncOutcome
    /// How many offline changes are waiting to be sent (deletes included).
    func pendingChangesCount() async -> Int
    /// Offline, the device is saved locally with `isPendingSync == true` and sent later.
    func create(_ draft: DeviceDraft) async throws -> Device
    func update(id: String, with draft: DeviceDraft) async throws -> Device
    @discardableResult
    func delete(_ device: Device) async throws -> WriteResult
    /// Local only: never calls the server.
    func setFavorite(_ isFavorite: Bool, deviceID: String) async throws
}
