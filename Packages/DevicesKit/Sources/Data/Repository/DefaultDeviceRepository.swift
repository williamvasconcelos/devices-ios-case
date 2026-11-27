import Domain
import Foundation

/// Offline-first repository: the UI reads only from the local store; the server is reached for refresh and writes,
/// and every successful server response is written to the local store, which then notifies observers.
///
/// Offline writes: the change is applied locally right away (marked `isPendingSync`) and queued in the outbox.
/// `syncPendingChanges()` sends the queue in order when the connection is back. While the queue isn't empty,
/// new writes are queued too, so the server always receives changes in the order they were made.
public final class DefaultDeviceRepository: DeviceRepository {
    private let remote: DevicesRemoteDataSource
    private let local: DevicesLocalDataSource
    private let syncGate = SyncGate()

    public init(remote: DevicesRemoteDataSource, local: DevicesLocalDataSource) {
        self.remote = remote
        self.local = local
    }

    // MARK: Reads

    public func devicesStream() -> AsyncStream<[Device]> {
        local.devicesStream()
    }

    public func deviceStream(id: String) -> AsyncStream<Device?> {
        let source = local.devicesStream()
        return AsyncStream { continuation in
            let task = Task {
                var hasEmitted = false
                var last: Device?
                for await devices in source {
                    let device = devices.first { $0.id == id }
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

    /// Sends the outbox first; only with an empty outbox does it fetch, so server data never overwrites unsent changes.
    /// Both lists are fetched in parallel and each kind is synced on its own: if only one request fails, the other
    /// kind is still updated and the failed kind keeps its local data.
    @discardableResult
    public func refresh() async throws -> SyncReport {
        let outcome = await syncGate.run { await self.sendPendingOperations() }
        if let blocking = outcome.blockingError {
            throw blocking
        }

        async let video = result { try await self.remote.fetchDevices(kind: .video) }
        async let alarm = result { try await self.remote.fetchDevices(kind: .alarm) }
        var firstError: DeviceError?
        for (kind, fetched) in await [(DeviceKind.video, video), (.alarm, alarm)] {
            switch fetched {
            case let .success(devices):
                do {
                    try await local.replaceDevices(ofKind: kind, with: devices)
                } catch {
                    firstError = firstError ?? .storage // keep going: the other kind can still be saved
                }
            case let .failure(error):
                firstError = firstError ?? error
            }
        }
        if let firstError {
            throw firstError
        }
        return outcome.report
    }

    public func pendingChangesCount() async -> Int {
        await (try? local.pendingOperations().count) ?? 0
    }

    public func syncPendingChanges() async -> SyncReport {
        await syncGate.run { await self.sendPendingOperations() }.report
    }

    // MARK: Writes

    public func create(_ draft: DeviceDraft) async throws -> Device {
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
            id: Device.localIDPrefix + UUID().uuidString, name: draft.name, details: draft.details, isPendingSync: true
        )
        try await storage {
            try await self.local.enqueue(PendingOperation(deviceID: device.id, action: .create(draft)))
            try await self.local.upsert(device)
        }
        return device
    }

    public func update(id: String, with draft: DeviceDraft) async throws -> Device {
        try validate(draft)
        let draft = draft.normalized()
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
            try await self.local.enqueue(PendingOperation(deviceID: id, action: .update(draft)))
            try await self.local.upsert(Device(id: id, name: draft.name, details: draft.details))
        }
        return try await storage { try await self.local.device(id: id) }
            ?? Device(id: id, name: draft.name, details: draft.details, isPendingSync: true)
    }

    @discardableResult
    public func delete(_ device: Device) async throws -> WriteResult {
        if device.isLocalOnly {
            // Never reached the server: dropping the queued create is enough.
            try await storage {
                try await self.local.enqueue(PendingOperation(deviceID: device.id, action: .delete(device.kind)))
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
            try await self.local.enqueue(PendingOperation(deviceID: device.id, action: .delete(device.kind)))
            try await self.local.deleteDevice(id: device.id)
        }
        return .queued
    }

    public func setFavorite(_ isFavorite: Bool, deviceID: String) async throws {
        try await storage { try await self.local.setFavorite(isFavorite, deviceID: deviceID) }
    }

    // MARK: - Outbox

    /// Sends queued operations oldest first. A transient error (offline, timeout, 5xx, token) stops the loop and
    /// keeps the rest for later. A rejection (409, 400, 404) discards that operation, undoes it locally where
    /// needed, and reports the device name.
    private func sendPendingOperations() async -> SyncOutcome {
        var report = SyncReport()
        let operations: [PendingOperation]
        do {
            operations = try await local.pendingOperations()
        } catch {
            return SyncOutcome(report: report, blockingError: .storage)
        }
        for (index, operation) in operations.enumerated() {
            do {
                try await send(operation)
                report.syncedCount += 1
            } catch {
                let error = error as? DeviceError ?? .unknown
                if error.isTransient {
                    report.remainingCount = operations.count - index
                    return SyncOutcome(report: report, blockingError: error)
                }
                report.rejected.append(operation.displayName)
                await discard(operation, after: error)
            }
        }
        return SyncOutcome(report: report, blockingError: nil)
    }

    private func send(_ operation: PendingOperation) async throws {
        switch operation.action {
        case let .create(draft):
            let created = try await mapped { try await self.remote.create(draft) }
            try await storage {
                try await self.local.completeCreate(localID: operation.deviceID, created: created, revision: operation.revision)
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

    /// Undoes a refused change locally. Updates are simply dropped: the next refresh restores the server version.
    private func discard(_ operation: PendingOperation, after error: DeviceError) async {
        try? await local.discardOperation(deviceID: operation.deviceID)
        switch (operation.action, error) {
        case (.create, _), (.update, .notFound):
            try? await local.deleteDevice(id: operation.deviceID)
        default:
            break
        }
    }

    // MARK: - Helpers

    private func hasPendingOperations() async throws -> Bool {
        try await storage { try await !self.local.pendingOperations().isEmpty }
    }

    private func validate(_ draft: DeviceDraft) throws {
        guard draft.validate().isEmpty else { throw DeviceError.invalidData([]) }
    }

    private func result<T>(_ work: @Sendable () async throws -> T) async -> Result<T, DeviceError> {
        do { return try await .success(mapped(work)) } catch { return .failure(error as? DeviceError ?? .unknown) }
    }

    @discardableResult
    private func mapped<T>(_ work: () async throws -> T) async throws -> T {
        do { return try await work() } catch let error as DeviceError { throw error } catch { throw DeviceError.unknown }
    }

    private func storage<T>(_ work: () async throws -> T) async throws -> T {
        do { return try await work() } catch let error as DeviceError { throw error } catch { throw DeviceError.storage }
    }
}

struct SyncOutcome: Sendable {
    var report: SyncReport
    /// Set when the outbox couldn't be fully sent (operations remain).
    var blockingError: DeviceError?
}

/// Makes concurrent sync requests (reconnect + pull to refresh) share one run instead of sending operations twice.
actor SyncGate {
    private var current: Task<SyncOutcome, Never>?

    func run(_ work: @escaping @Sendable () async -> SyncOutcome) async -> SyncOutcome {
        if let current {
            return await current.value
        }
        let task = Task { await work() }
        current = task
        let outcome = await task.value
        current = nil
        return outcome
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
