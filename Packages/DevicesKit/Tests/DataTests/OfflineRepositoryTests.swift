@testable import Data
import Domain
import Testing

/// Offline writes and outbox sync, with a fake server and a real Core Data store.
struct OfflineRepositoryTests {
    let remote = FakeRemote()
    let local: CoreDataDevicesStore
    let repository: DefaultDeviceRepository

    init() throws {
        local = try CoreDataDevicesStore(storeType: .inMemory)
        repository = DefaultDeviceRepository(remote: remote, local: local)
    }

    private func goOffline() async {
        await remote.setCreate(.failure(.offline))
        await remote.setUpdate(.failure(.offline))
        await remote.setDeleteError(.offline)
        await remote.set(.video, .failure(.offline))
        await remote.set(.alarm, .failure(.offline))
    }

    @Test func offlineCreateIsSavedLocallyAndQueued() async throws {
        await goOffline()
        let device = try await repository.create(Fixture.videoDraft)

        #expect(device.isLocalOnly)
        #expect(device.isPendingSync)
        #expect(try await local.fetchDevices().map(\.name) == ["Nova câmera"])
        #expect(try await local.pendingOperations().count == 1)
    }

    @Test func reconnectSendsTheQueueAndSwapsTheTemporaryId() async throws {
        await goOffline()
        let offline = try await repository.create(Fixture.videoDraft)
        try await repository.setFavorite(true, deviceID: offline.id)

        let fromServer = Device(id: "srv-1", name: "Nova câmera", details: Fixture.videoDraft.details)
        await remote.setCreate(.success(fromServer))
        let report = await repository.syncPendingChanges()

        #expect(report == SyncReport(syncedCount: 1))
        let devices = try await local.fetchDevices()
        #expect(devices.map(\.id) == ["srv-1"])
        #expect(devices.first?.isFavorite == true) // favorite follows the new id
        #expect(devices.first?.isPendingSync == false)
    }

    @Test func offlineEditAndDeleteAreQueuedAndSentInOrder() async throws {
        try await local.upsert(Fixture.camera)
        try await local.upsert(Fixture.alarm)
        await goOffline()

        let edited = try await repository.update(id: "v1", with: Fixture.videoDraft)
        let deleteResult = try await repository.delete(Fixture.alarm)
        #expect(edited.isPendingSync)
        #expect(deleteResult == .queued)
        #expect(try await local.fetchDevices().map(\.id) == ["v1"])

        await remote.setUpdate(.success(Device(id: "v1", name: "Nova câmera", details: Fixture.videoDraft.details)))
        await remote.setDeleteError(nil)
        let report = await repository.syncPendingChanges()

        #expect(report.syncedCount == 2)
        #expect(await remote.calls.suffix(2) == ["update v1", "delete a1"])
        #expect(try await local.pendingOperations().isEmpty)
    }

    @Test func whileTheQueueIsNotEmptyNewWritesAreQueuedToo() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        // Connection back, but the queue hasn't been sent yet: a new write must not jump ahead of it.
        await remote.setCreate(.success(Fixture.camera))
        let second = try await repository.create(Fixture.alarmDraft)
        #expect(second.isPendingSync)
        #expect(await remote.calls.filter { $0.hasPrefix("create") }.count == 1) // only the failed first attempt
    }

    @Test func createThenDeleteOfflineNeverReachesTheServer() async throws {
        await goOffline()
        let device = try await repository.create(Fixture.videoDraft)
        let result = try await repository.delete(device)

        #expect(result == .synced)
        #expect(try await local.pendingOperations().isEmpty)
        #expect(try await local.fetchDevices().isEmpty)
    }

    @Test func rejectedCreateIsDiscardedAndReported() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)

        await remote.setCreate(.failure(.conflict))
        let report = await repository.syncPendingChanges()

        #expect(report.rejected == ["Nova câmera"])
        #expect(try await local.pendingOperations().isEmpty)
        #expect(try await local.fetchDevices().isEmpty)
    }

    @Test func stillOfflineKeepsTheQueue() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        let report = await repository.syncPendingChanges()
        #expect(report.remainingCount == 1)
        #expect(try await local.pendingOperations().count == 1)
    }

    @Test func refreshSendsTheQueueBeforeFetching() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)

        let fromServer = Device(id: "srv-1", name: "Nova câmera", details: Fixture.videoDraft.details)
        await remote.setCreate(.success(fromServer))
        await remote.set(.video, .success([fromServer]))
        await remote.set(.alarm, .success([]))
        let report = try await repository.refresh()

        #expect(report.syncedCount == 1)
        #expect(try await local.fetchDevices().map(\.id) == ["srv-1"]) // no duplicate from the fetch
    }

    @Test func refreshWithUnsentQueueReportsTheConnectionErrorAndKeepsLocalData() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        await #expect(throws: DeviceError.offline) { try await repository.refresh() }
        #expect(try await local.fetchDevices().count == 1)
    }

    @Test func concurrentSyncsSendEachOperationOnce() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        await remote.setCreate(.success(Fixture.camera))

        async let first = repository.syncPendingChanges()
        async let second = repository.syncPendingChanges()
        _ = await (first, second)

        #expect(await remote.calls.filter { $0.hasPrefix("create") }.count == 2) // 1 offline attempt + 1 sync
    }
}
