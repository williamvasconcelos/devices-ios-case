/// Local side of the repository: the single source of truth the UI reads from.
protocol DeviceLocalStoreProtocol: Sendable {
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

    // MARK: Outbox (offline changes)

    /// Queues a change, merging it with the one already queued for the same device.
    func enqueue(_ operation: PendingOperation) async throws
    /// Queued changes, oldest first.
    func pendingOperations() async throws -> [PendingOperation]
    /// Removes a sent change and stores the server's version of the device, unless the change was modified
    /// meanwhile (different revision).
    func completeOperation(deviceID: String, revision: Int, serverDevice: Device?) async throws
    /// Saves `failedAttempts` and `mayHaveBeenApplied` of a change that failed to send, unless it was modified
    /// meanwhile (different revision).
    func recordFailedAttempt(_ operation: PendingOperation) async throws
    func discardOperation(deviceID: String) async throws
    /// Replaces a local-only device (temporary id) with the one the server created.
    func completeCreate(localID: String, created: Device, revision: Int) async throws
}
