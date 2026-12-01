import Foundation
import os

/// Offline-first repository: the UI reads only from the local store; the server is reached for refresh and writes,
/// and every successful server response is written to the local store, which then notifies observers.
///
/// Offline writes: the change is applied locally right away (marked `isPendingSync`) and queued in the outbox.
/// `refresh()` sends the queue in order before fetching. While the queue isn't empty, new writes are queued too,
/// so the server always receives changes in the order they were made.
final class DeviceRepository: DeviceRepositoryProtocol {
    /// After this many sends answered with a server failure (5xx, unreadable response), a queued change is dropped
    /// and reported, so one change the server can't process doesn't hold back the rest of the queue forever.
    static let maxFailedAttempts = 5

    private let remote: DeviceServiceProtocol
    private let local: DeviceLocalStoreProtocol
    private let clock: ClockProtocol
    private let idGenerator: IDGeneratorProtocol
    private let syncGate = SyncGate()
    private let replacements = DeviceIDReplacements()

    /// Dependencies come in through the initializer (protocols), wired by `DependencyContainer`.
    init(
        service: DeviceServiceProtocol,
        localStore: DeviceLocalStoreProtocol,
        clock: ClockProtocol = SystemClock(),
        idGenerator: IDGeneratorProtocol = UUIDGenerator()
    ) {
        remote = service
        local = localStore
        self.clock = clock
        self.idGenerator = idGenerator
    }

    // MARK: Reads

    func devicesStream() -> AsyncStream<[Device]> {
        local.devicesStream()
    }

    func deviceStream(id: String) -> AsyncStream<Device?> {
        let source = local.devicesStream()
        let replacements = replacements
        return AsyncStream { continuation in
            let task = Task {
                var hasEmitted = false
                var last: Device?
                for await devices in source {
                    // A device created offline gets the server's id when it syncs: keep following it.
                    let currentID = replacements.currentID(for: id)
                    let device = devices.first { $0.id == currentID }
                    if !hasEmitted || device != last { // only real changes reach the screen
                        continuation.yield(device)
                        hasEmitted = true
                        last = device
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: Sync

    /// Sends the outbox, then fetches both lists in parallel and syncs each kind on its own: if only one request
    /// fails, the other kind is still updated and the failed kind keeps its local data.
    ///
    /// The fetch is skipped only when the server didn't answer the outbox (offline, timeout) or the caller gave up:
    /// another request would end the same way. Any other outbox error concerns one queued change, and the lists can
    /// still be fetched safely, because devices with a queued change keep their local state (`replaceDevices`).
    func refresh() async -> SyncOutcome {
        let outbox = await syncGate.run { await self.sendPendingOperations() }
        switch outbox.error {
        case .offline?, .timeout?, .cancelled?:
            return outbox
        default:
            break
        }

        async let video = result { try await self.remote.fetchDevices(kind: .video) }
        async let alarm = result { try await self.remote.fetchDevices(kind: .alarm) }
        var fetchError: DeviceError?
        for (kind, fetched) in await [(DeviceKind.video, video), (.alarm, alarm)] {
            switch fetched {
            case let .success(devices):
                do {
                    try await local.replaceDevices(ofKind: kind, with: devices)
                } catch {
                    let description = String(describing: error)
                    Logger.sync
                        .error("Saving the \(kind.rawValue, privacy: .public) list failed: \(description, privacy: .public)")
                    fetchError = fetchError ?? .storage // keep going: the other kind can still be saved
                }
            case let .failure(error):
                fetchError = fetchError ?? error
            }
        }
        // The outbox error comes first: it's the one holding back the user's own changes.
        return SyncOutcome(report: outbox.report, error: outbox.error ?? fetchError)
    }

    /// Sends queued offline changes only, without fetching the lists.
    func syncPendingChanges() async -> SyncOutcome {
        await syncGate.run { await self.sendPendingOperations() }
    }

    func pendingChangesCount() async -> Int {
        do {
            return try await local.pendingOperations().count
        } catch {
            Logger.sync.error("Counting the queued changes failed: \(String(describing: error), privacy: .public)")
            return 0
        }
    }

    // MARK: Writes

    func create(_ draft: DeviceDraft) async throws -> Device {
        try validate(draft)
        let draft = draft.normalized()
        if try await !hasPendingOperations() {
            do {
                let created = try await mapped { try await self.remote.create(draft) }
                try await storage { try await self.local.upsert(created) }
                return created
            } catch DeviceError.offline {
                // fall through: queue it
            }
        }
        let device = Device(
            id: Device.localIDPrefix + idGenerator.makeID(), name: draft.name, details: draft.details, isPendingSync: true
        )
        try await storage {
            try await self.local.enqueue(self.operation(device.id, .create(draft)))
            try await self.local.upsert(device)
        }
        return device
    }

    func update(id: String, with draft: DeviceDraft) async throws -> Device {
        try validate(draft)
        let draft = draft.normalized()
        let id = replacements.currentID(for: id) // the form may have opened before the device synced
        let mustQueue = id.hasPrefix(Device.localIDPrefix) // not on the server yet: merges into the queued create
        if !mustQueue, try await !hasPendingOperations() {
            do {
                let updated = try await mapped { try await self.remote.update(id: id, with: draft) }
                try await storage { try await self.local.upsert(updated) }
                // Server data plus the local favorite flag, which `upsert` never touches.
                return try await storage { try await self.local.device(id: id) } ?? updated
            } catch DeviceError.offline {
                // fall through: queue it
            }
        }
        try await storage {
            try await self.local.enqueue(self.operation(id, .update(draft)))
            try await self.local.upsert(Device(id: id, name: draft.name, details: draft.details))
        }
        return try await storage { try await self.local.device(id: id) }
            ?? Device(id: id, name: draft.name, details: draft.details, isPendingSync: true)
    }

    @discardableResult
    func delete(_ device: Device) async throws -> WriteResult {
        let device = current(device)
        if device.isLocalOnly {
            // Never reached the server: dropping the queued create is enough.
            try await storage {
                try await self.local.enqueue(self.operation(device.id, .delete(device.kind)))
                try await self.local.deleteDevice(id: device.id)
            }
            return .synced
        }
        if try await !hasPendingOperations() {
            do {
                try await mapped { try await self.remote.delete(id: device.id, kind: device.kind) }
                try await storage { try await self.local.deleteDevice(id: device.id) }
                return .synced
            } catch DeviceError.notFound {
                // Already gone on the server (e.g. removed elsewhere): finish the job locally.
                try await storage { try await self.local.deleteDevice(id: device.id) }
                return .synced
            } catch DeviceError.offline {
                // fall through: queue it
            }
        }
        try await storage {
            try await self.local.enqueue(self.operation(device.id, .delete(device.kind)))
            try await self.local.deleteDevice(id: device.id)
        }
        return .queued
    }

    func setFavorite(_ isFavorite: Bool, deviceID: String) async throws {
        let deviceID = replacements.currentID(for: deviceID)
        try await storage { try await self.local.setFavorite(isFavorite, deviceID: deviceID) }
    }

    // MARK: - Outbox

    /// Sends queued operations oldest first.
    /// - A transient error (offline, timeout, 5xx, token) stops the loop and keeps the rest for later, in order.
    /// - A rejection (409, 400, 404) discards that operation, undoes it locally where needed, and reports the
    ///   device name. So does a server failure repeated `maxFailedAttempts` times.
    private func sendPendingOperations() async -> SyncOutcome {
        var report = SyncReport()
        let operations: [PendingOperation]
        do {
            operations = try await local.pendingOperations()
        } catch {
            Logger.sync.error("Reading the outbox failed: \(String(describing: error), privacy: .public)")
            return SyncOutcome(report: report, error: .storage)
        }
        for operation in operations {
            do {
                try await send(operation)
                report.syncedCount += 1
            } catch {
                let error = DeviceError(error)
                if error.isTransient {
                    let failedAttempts = operation.failedAttempts + (error.countsTowardRetryLimit ? 1 : 0)
                    if failedAttempts < Self.maxFailedAttempts {
                        await keepForLater(operation, failedAttempts: failedAttempts, after: error)
                        return SyncOutcome(report: report, error: error)
                    }
                    let description = String(describing: error)
                    Logger.sync
                        .error("Dropping a change after \(failedAttempts) failed attempts: \(description, privacy: .public)")
                } else {
                    Logger.sync.notice("The server refused a queued change: \(String(describing: error), privacy: .public)")
                }
                report.rejected.append(operation.displayName)
                await discard(operation, after: error)
            }
        }
        return SyncOutcome(report: report)
    }

    private func send(_ operation: PendingOperation) async throws {
        switch operation.action {
        case let .create(draft):
            let created: Device
            if operation.mayHaveBeenApplied, let existing = try await findOnServer(draft) {
                // An earlier attempt timed out after the server had created it: adopt that device, so the retry
                // doesn't hit the unique serial/MAC (409) and the user's device isn't discarded.
                Logger.sync.info("A timed-out create was found on the server")
                created = existing
            } else {
                created = try await mapped { try await self.remote.create(draft) }
            }
            replacements.record(operation.deviceID, replacedBy: created.id) // before the save that swaps the id
            do {
                try await storage {
                    try await self.local.completeCreate(
                        localID: operation.deviceID, created: created, revision: operation.revision
                    )
                }
            } catch {
                // The server has the device but the swap couldn't be saved: it keeps its temporary id, and the next
                // sync looks it up on the server instead of creating it again.
                replacements.forget(operation.deviceID)
                var unsaved = operation
                unsaved.mayHaveBeenApplied = true
                try? await local.recordFailedAttempt(unsaved)
                throw error
            }
        case let .update(draft):
            let updated = try await mapped { try await self.remote.update(id: operation.deviceID, with: draft) }
            try await storage {
                try await self.local.completeOperation(
                    deviceID: operation.deviceID, revision: operation.revision, serverDevice: updated
                )
            }
        case let .delete(kind):
            do {
                try await mapped { try await self.remote.delete(id: operation.deviceID, kind: kind) }
            } catch DeviceError.notFound {
                // Already gone: that's what we wanted.
            }
            try await storage {
                try await self.local.completeOperation(
                    deviceID: operation.deviceID,
                    revision: operation.revision,
                    serverDevice: nil
                )
            }
        }
    }

    /// The device the server already has with the draft's serial number or MAC address, if any.
    private func findOnServer(_ draft: DeviceDraft) async throws -> Device? {
        let devices = try await mapped { try await self.remote.fetchDevices(kind: draft.kind) }
        return devices.first { $0.details.hardwareID == draft.details.hardwareID }
    }

    /// Keeps a change that failed to send, with its updated bookkeeping: one more failed attempt if the server
    /// caused it, and, after a timeout on a create, a note to look for the device on the server before resending.
    private func keepForLater(_ operation: PendingOperation, failedAttempts: Int, after error: DeviceError) async {
        Logger.sync.info("Sync stopped, changes kept for later: \(String(describing: error), privacy: .public)")
        var updated = operation
        updated.failedAttempts = failedAttempts
        if error == .timeout, case .create = operation.action {
            updated.mayHaveBeenApplied = true
        }
        guard updated != operation else { return }
        do {
            try await local.recordFailedAttempt(updated)
        } catch {
            Logger.sync.error("Saving the attempt count failed: \(String(describing: error), privacy: .public)")
        }
    }

    /// Undoes a discarded change locally. Updates are simply dropped: the next refresh restores the server version.
    private func discard(_ operation: PendingOperation, after error: DeviceError) async {
        do {
            try await local.discardOperation(deviceID: operation.deviceID)
            switch (operation.action, error) {
            case (.create, _), (.update, .notFound):
                try await local.deleteDevice(id: operation.deviceID)
            default:
                break
            }
        } catch {
            Logger.sync.error("Discarding a queued change failed: \(String(describing: error), privacy: .public)")
        }
    }

    // MARK: - Helpers

    /// A queued change stamped with the injected clock (keeps the queue order testable).
    private func operation(_ deviceID: String, _ action: PendingOperationAction) -> PendingOperation {
        PendingOperation(deviceID: deviceID, action: action, createdAt: clock.now())
    }

    /// The same device under its current id, for a value captured before its temporary id was replaced.
    private func current(_ device: Device) -> Device {
        let id = replacements.currentID(for: device.id)
        guard id != device.id else { return device }
        return Device(
            id: id, name: device.name, details: device.details,
            isFavorite: device.isFavorite, isPendingSync: device.isPendingSync
        )
    }

    private func hasPendingOperations() async throws -> Bool {
        try await storage { try await !self.local.pendingOperations().isEmpty }
    }

    private func validate(_ draft: DeviceDraft) throws {
        guard draft.validate().isEmpty else { throw DeviceError.invalidData([]) }
    }

    private func result<T>(_ work: @Sendable () async throws -> T) async -> Result<T, DeviceError> {
        do { return try await .success(mapped(work)) } catch { return .failure(DeviceError(error)) }
    }

    @discardableResult
    private func mapped<T>(_ work: () async throws -> T) async throws -> T {
        do { return try await work() } catch { throw DeviceError(error) }
    }

    private func storage<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let error as DeviceError {
            throw error
        } catch is CancellationError {
            throw DeviceError.cancelled
        } catch {
            Logger.persistence.error("Local database error: \(String(describing: error), privacy: .public)")
            throw DeviceError.storage
        }
    }
}

private extension PendingOperation {
    var displayName: String {
        switch action {
        case let .create(draft), let .update(draft): draft.name
        case .delete: "Remoção de dispositivo"
        }
    }
}
