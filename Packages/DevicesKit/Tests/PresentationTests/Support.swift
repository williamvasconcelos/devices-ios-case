import Domain
import Foundation
@testable import Presentation

/// Controllable repository: tests push database emissions and choose what each call returns.
final class FakeRepository: DeviceRepository, @unchecked Sendable {
    private let lock = NSLock()
    private var _calls: [String] = []
    private var continuations: [AsyncStream<[Device]>.Continuation] = []
    private var current: [Device]

    var refreshError: DeviceError?
    var writeError: DeviceError?
    var createdDevice = Device(id: "new", name: "Nova", details: .video(VideoInfo(serial: "S", username: "u", password: "p")))

    init(devices: [Device] = []) {
        current = devices
    }

    var calls: [String] {
        lock.withLock { _calls }
    }

    private func record(_ call: String) {
        lock.withLock { _calls.append(call) }
    }

    /// Simulates a database change.
    func emit(_ devices: [Device]) {
        let targets = lock.withLock {
            current = devices
            return continuations
        }
        targets.forEach { $0.yield(devices) }
    }

    func devicesStream() -> AsyncStream<[Device]> {
        let (stream, continuation) = AsyncStream<[Device]>.makeStream()
        let devices = lock.withLock {
            continuations.append(continuation)
            return current
        }
        continuation.yield(devices)
        return stream
    }

    func deviceStream(id: String) -> AsyncStream<Device?> {
        let source = devicesStream()
        return AsyncStream { continuation in
            let task = Task {
                for await devices in source {
                    continuation.yield(devices.first { $0.id == id })
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    var syncReport = SyncReport()
    var deleteResult = WriteResult.synced

    @discardableResult
    func refresh() async throws -> SyncReport {
        record("refresh")
        if let refreshError {
            throw refreshError
        }
        return SyncReport() // the queue was already sent by syncPendingChanges()
    }

    func syncPendingChanges() async -> SyncReport {
        record("sync")
        return syncReport
    }

    var pendingCount = 0

    func pendingChangesCount() async -> Int {
        pendingCount
    }

    func create(_ draft: DeviceDraft) async throws -> Device {
        record("create \(draft.name)")
        if let writeError {
            throw writeError
        }
        return createdDevice
    }

    func update(id: String, with draft: DeviceDraft) async throws -> Device {
        record("update \(id) \(draft.name)")
        if let writeError {
            throw writeError
        }
        return createdDevice
    }

    @discardableResult
    func delete(_ device: Device) async throws -> WriteResult {
        record("delete \(device.id)")
        if let writeError {
            throw writeError
        }
        return deleteResult
    }

    func setFavorite(_ isFavorite: Bool, deviceID: String) async throws {
        record("favorite \(deviceID) \(isFavorite)")
        if let writeError {
            throw writeError
        }
    }
}

enum Fixture {
    static let camera = Device(
        id: "v1",
        name: "Câmera Garagem",
        details: .video(VideoInfo(serial: "ABC123", username: "admin", password: "1234"))
    )
    static let alarm = Device(
        id: "a1", name: "Central Casa", details: .alarm(AlarmInfo(macAddress: "A0B1C2D3E4F5", password: "1234")), isFavorite: true
    )
}

struct WaitTimeout: Error {}

/// Polls a main-actor condition until it holds (state flows through async streams, so it settles asynchronously).
@MainActor
func waitUntil(timeout: Duration = .seconds(2), _ condition: @MainActor () -> Bool) async throws {
    let deadline = ContinuousClock.now + timeout
    while !condition() {
        guard ContinuousClock.now < deadline else { throw WaitTimeout() }
        try await Task.sleep(for: .milliseconds(5))
    }
}

/// Connectivity the test controls.
final class FakeNetwork: NetworkMonitoring, @unchecked Sendable {
    private let lock = NSLock()
    private var continuations: [AsyncStream<Bool>.Continuation] = []
    private let initial: Bool

    init(online: Bool) {
        initial = online
    }

    func updates() -> AsyncStream<Bool> {
        let (stream, continuation) = AsyncStream<Bool>.makeStream()
        lock.withLock { continuations.append(continuation) }
        continuation.yield(initial)
        return stream
    }

    func set(online: Bool) {
        lock.withLock { continuations }.forEach { $0.yield(online) }
    }
}
