@testable import Devices
import os

/// Repository for ViewModel tests. Everything is decided up front by the test:
/// - `emissions` is what the database stream sends, in order, before it ends. A finite stream makes
///   `viewModel.start()` return, so the test checks the final state right after `await`, without waiting;
/// - each method returns the configured result and records a `RepositoryCall`.
///
/// All state sits behind one lock: the ViewModel calls the mock off the main actor (the protocol's methods aren't
/// isolated) while the test configures and reads it on the main actor.
final class DeviceRepositoryMock: DeviceRepositoryProtocol {
    private struct State {
        var calls: [RepositoryCall] = []
        var emissions: [[Device]]
        var refreshOutcome = SyncOutcome()
        var pendingCount = 0
        var createResult: Result<Device, DeviceError> = .success(Fixture.camera)
        var updateResult: Result<Device, DeviceError> = .success(Fixture.camera)
        var deleteResult: Result<WriteResult, DeviceError> = .success(.synced)
        var favoriteError: DeviceError?
        var refreshGate: TestGate?
    }

    private let state: OSAllocatedUnfairLock<State>

    init(emissions: [[Device]] = [[]]) {
        state = OSAllocatedUnfairLock(initialState: State(emissions: emissions))
    }

    var calls: [RepositoryCall] {
        state.withLock { $0.calls }
    }

    var emissions: [[Device]] {
        get { state.withLock { $0.emissions } }
        set { state.withLock { $0.emissions = newValue } }
    }

    var refreshOutcome: SyncOutcome {
        get { state.withLock { $0.refreshOutcome } }
        set { state.withLock { $0.refreshOutcome = newValue } }
    }

    var pendingCount: Int {
        get { state.withLock { $0.pendingCount } }
        set { state.withLock { $0.pendingCount = newValue } }
    }

    var createResult: Result<Device, DeviceError> {
        get { state.withLock { $0.createResult } }
        set { state.withLock { $0.createResult = newValue } }
    }

    var updateResult: Result<Device, DeviceError> {
        get { state.withLock { $0.updateResult } }
        set { state.withLock { $0.updateResult = newValue } }
    }

    var deleteResult: Result<WriteResult, DeviceError> {
        get { state.withLock { $0.deleteResult } }
        set { state.withLock { $0.deleteResult = newValue } }
    }

    var favoriteError: DeviceError? {
        get { state.withLock { $0.favoriteError } }
        set { state.withLock { $0.favoriteError = newValue } }
    }

    /// When set, `refresh()` doesn't return until the test opens the gate.
    var refreshGate: TestGate? {
        get { state.withLock { $0.refreshGate } }
        set { state.withLock { $0.refreshGate = newValue } }
    }

    private func record(_ call: RepositoryCall) {
        state.withLock { $0.calls.append(call) }
    }

    func devicesStream() -> AsyncStream<[Device]> {
        let emissions = emissions
        return AsyncStream { continuation in
            emissions.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }

    func deviceStream(id: String) -> AsyncStream<Device?> {
        let emissions = emissions
        return AsyncStream { continuation in
            emissions.forEach { devices in continuation.yield(devices.first { $0.id == id }) }
            continuation.finish()
        }
    }

    func refresh() async -> SyncOutcome {
        record(.refresh)
        await refreshGate?.wait()
        return refreshOutcome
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
