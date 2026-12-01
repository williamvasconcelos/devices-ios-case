@testable import Devices
import os

/// The real store, except that `completeCreate` fails the first `failures` times, as a full disk would. Everything
/// else is forwarded, so the test still exercises Core Data.
final class FailingCompleteCreateStore: DeviceLocalStoreProtocol {
    private let base: DeviceLocalStore
    private let failuresLeft: OSAllocatedUnfairLock<Int>

    init(wrapping base: DeviceLocalStore, failures: Int = 1) {
        self.base = base
        failuresLeft = OSAllocatedUnfairLock(initialState: failures)
    }

    func completeCreate(localID: String, created: Device, revision: Int) async throws {
        let shouldFail = failuresLeft.withLock { left in
            defer { left = max(0, left - 1) }
            return left > 0
        }
        if shouldFail {
            throw DeviceError.storage
        }
        try await base.completeCreate(localID: localID, created: created, revision: revision)
    }

    func devicesStream() -> AsyncStream<[Device]> {
        base.devicesStream()
    }

    func device(id: String) async throws -> Device? {
        try await base.device(id: id)
    }

    func replaceDevices(ofKind kind: DeviceKind, with remote: [Device]) async throws {
        try await base.replaceDevices(ofKind: kind, with: remote)
    }

    func upsert(_ device: Device) async throws {
        try await base.upsert(device)
    }

    func deleteDevice(id: String) async throws {
        try await base.deleteDevice(id: id)
    }

    func setFavorite(_ isFavorite: Bool, deviceID: String) async throws {
        try await base.setFavorite(isFavorite, deviceID: deviceID)
    }

    func enqueue(_ operation: PendingOperation) async throws {
        try await base.enqueue(operation)
    }

    func pendingOperations() async throws -> [PendingOperation] {
        try await base.pendingOperations()
    }

    func completeOperation(deviceID: String, revision: Int, serverDevice: Device?) async throws {
        try await base.completeOperation(deviceID: deviceID, revision: revision, serverDevice: serverDevice)
    }

    func recordFailedAttempt(_ operation: PendingOperation) async throws {
        try await base.recordFailedAttempt(operation)
    }

    func discardOperation(deviceID: String) async throws {
        try await base.discardOperation(deviceID: deviceID)
    }
}
