@testable import Devices
import Foundation

/// Repository for ViewModel tests. Everything is decided up front by the test:
/// - `emissions` is what the database stream sends, in order, before it ends. A finite stream makes
///   `viewModel.start()` return, so the test checks the final state right after `await`, without waiting;
/// - each method returns the configured result and records a `Call`.
final class DeviceRepositoryMock: DeviceRepositoryProtocol, @unchecked Sendable {
    enum Call: Equatable {
        case syncPendingChanges
        case refresh
        case create(name: String)
        case update(id: String, name: String)
        case delete(id: String)
        case setFavorite(id: String, isFavorite: Bool)
    }

    // The lock makes the mock safe to touch from the ViewModel (main actor) and from the test.
    private let lock = NSLock()
    private var recorded: [Call] = []

    var emissions: [[Device]]
    var syncReport = SyncReport()
    var refreshResult: Result<SyncReport, DeviceError> = .success(SyncReport())
    var pendingCount = 0
    var createResult: Result<Device, DeviceError> = .success(Fixture.camera)
    var updateResult: Result<Device, DeviceError> = .success(Fixture.camera)
    var deleteResult: Result<WriteResult, DeviceError> = .success(.synced)
    var favoriteError: DeviceError?

    init(emissions: [[Device]] = [[]]) {
        self.emissions = emissions
    }

    var calls: [Call] {
        lock.withLock { recorded }
    }

    private func record(_ call: Call) {
        lock.withLock { recorded.append(call) }
    }

    func devicesStream() -> AsyncStream<[Device]> {
        AsyncStream { continuation in
            emissions.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }

    func deviceStream(id: String) -> AsyncStream<Device?> {
        AsyncStream { continuation in
            emissions.forEach { devices in continuation.yield(devices.first { $0.id == id }) }
            continuation.finish()
        }
    }

    func refresh() async throws -> SyncReport {
        record(.refresh)
        return try refreshResult.get()
    }

    func syncPendingChanges() async -> SyncReport {
        record(.syncPendingChanges)
        return syncReport
    }

    func pendingChangesCount() async -> Int {
        pendingCount
    }

    func create(_ draft: DeviceDraft) async throws -> Device {
        record(.create(name: draft.name))
        return try createResult.get()
    }

    func update(id: String, with draft: DeviceDraft) async throws -> Device {
        record(.update(id: id, name: draft.name))
        return try updateResult.get()
    }

    func delete(_ device: Device) async throws -> WriteResult {
        record(.delete(id: device.id))
        return try deleteResult.get()
    }

    func setFavorite(_ isFavorite: Bool, deviceID: String) async throws {
        record(.setFavorite(id: deviceID, isFavorite: isFavorite))
        if let favoriteError {
            throw favoriteError
        }
    }
}
