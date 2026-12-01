@testable import Devices
import Testing

/// Offline writes and outbox sync, with a fake server and a real Core Data store.
struct OfflineQueueTests {
    let remote = DeviceServiceMock()
    let local: DeviceLocalStore
    let repository: DeviceRepository

    init() throws {
        local = try DeviceLocalStore(storeType: .inMemory)
        repository = DeviceRepository(service: remote, localStore: local, clock: ClockMock(), idGenerator: IDGeneratorMock())
    }

    private func goOffline() async {
        await remote.setCreate(.failure(.offline))
        await remote.setUpdate(.failure(.offline))
        await remote.setDeleteError(.offline)
        await remote.set(.video, .failure(.offline))
        await remote.set(.alarm, .failure(.offline))
    }

    @Test func test_offlineCreateIsSavedLocallyAndQueued() async throws {
        await goOffline()
        let device = try await repository.create(Fixture.videoDraft)

        #expect(device.id == "local-id-1") // temporary id from the injected generator
        #expect(device.isPendingSync)
        #expect(try await local.fetchDevices().map(\.name) == ["Nova câmera"])
        #expect(try await local.pendingOperations().count == 1)
    }

    @Test func test_reconnectSendsTheQueueAndSwapsTheTemporaryId() async throws {
        await goOffline()
        let offline = try await repository.create(Fixture.videoDraft)
        try await repository.setFavorite(true, deviceID: offline.id)

        let fromServer = Device(id: "srv-1", name: "Nova câmera", details: Fixture.videoDraft.details)
        await remote.setCreate(.success(fromServer))
        let outcome = await repository.syncPendingChanges()

        #expect(outcome == SyncOutcome(report: SyncReport(syncedCount: 1)))
        let devices = try await local.fetchDevices()
        #expect(devices.map(\.id) == ["srv-1"])
        #expect(devices.first?.isFavorite == true) // favorite follows the new id
        #expect(devices.first?.isPendingSync == false)
    }

    @Test func test_offlineEditAndDeleteAreQueuedAndSentInOrder() async throws {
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
        let outcome = await repository.syncPendingChanges()

        #expect(outcome.report.syncedCount == 2)
        #expect(await remote.calls.suffix(2) == ["update v1", "delete a1"])
        #expect(try await local.pendingOperations().isEmpty)
    }

    @Test func test_whileTheQueueIsNotEmptyNewWritesAreQueuedToo() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        // Connection back, but the queue hasn't been sent yet: a new write must not jump ahead of it.
        await remote.setCreate(.success(Fixture.camera))
        let second = try await repository.create(Fixture.alarmDraft)
        #expect(second.isPendingSync)
        #expect(await remote.calls.filter { $0.hasPrefix("create") }.count == 1) // only the failed first attempt
    }

    @Test func test_createThenDeleteOfflineNeverReachesTheServer() async throws {
        await goOffline()
        let device = try await repository.create(Fixture.videoDraft)
        let result = try await repository.delete(device)

        #expect(result == .synced)
        #expect(try await local.pendingOperations().isEmpty)
        #expect(try await local.fetchDevices().isEmpty)
    }

    @Test func test_rejectedCreateIsDiscardedAndReported() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)

        await remote.setCreate(.failure(.conflict))
        let outcome = await repository.syncPendingChanges()

        #expect(outcome.report.rejected == ["Nova câmera"])
        #expect(try await local.pendingOperations().isEmpty)
        #expect(try await local.fetchDevices().isEmpty)
    }

    @Test func test_stillOfflineKeepsTheQueue() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        let outcome = await repository.syncPendingChanges()
        #expect(outcome.error == .offline)
        #expect(try await local.pendingOperations().count == 1)
    }

    @Test func test_refreshSendsTheQueueBeforeFetching() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)

        let fromServer = Device(id: "srv-1", name: "Nova câmera", details: Fixture.videoDraft.details)
        await remote.setCreate(.success(fromServer))
        await remote.set(.video, .success([fromServer]))
        await remote.set(.alarm, .success([]))
        let outcome = await repository.refresh()

        #expect(outcome.report.syncedCount == 1)
        #expect(try await local.fetchDevices().map(\.id) == ["srv-1"]) // no duplicate from the fetch
    }

    @Test func test_refreshWithUnsentQueueReportsTheConnectionErrorAndKeepsLocalData() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        #expect(await repository.refresh().error == .offline)
        #expect(try await local.fetchDevices().count == 1)
        #expect(await remote.calls.filter { $0.hasPrefix("fetch") }.isEmpty) // no answer from the server: no fetch
    }

    @Test func test_concurrentSyncsSendEachOperationOnce() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        await remote.setCreate(.success(Fixture.camera))

        async let first = repository.syncPendingChanges()
        async let second = repository.syncPendingChanges()
        _ = await (first, second)

        #expect(await remote.calls.filter { $0.hasPrefix("create") }.count == 2) // 1 offline attempt + 1 sync
    }

    // MARK: Server failures and the retry limit

    @Test func test_serverFailureOnAQueuedChange_stillUpdatesTheLists() async throws {
        await goOffline()
        let queued = try await repository.create(Fixture.videoDraft)
        await remote.setCreate(.failure(.server(statusCode: 500)))
        await remote.set(.video, .success([Fixture.camera]))
        await remote.set(.alarm, .success([Fixture.alarm]))

        let outcome = await repository.refresh()

        #expect(outcome.error == .server(statusCode: 500)) // the user still hears about it
        let ids = try await Set(local.fetchDevices().map(\.id))
        #expect(ids == [queued.id, "v1", "a1"]) // lists updated, and the queued device kept
    }

    @Test func test_aChangeTheServerKeepsFailing_isDroppedAfterTheRetryLimit() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        await remote.setCreate(.failure(.server(statusCode: 500)))

        for attempt in 1 ..< DeviceRepository.maxFailedAttempts {
            #expect(await repository.syncPendingChanges().error == .server(statusCode: 500))
            #expect(try await local.pendingOperations().first?.failedAttempts == attempt)
        }
        let last = await repository.syncPendingChanges()

        #expect(last.report.rejected == ["Nova câmera"]) // reported like a refusal
        #expect(try await local.pendingOperations().isEmpty) // so the rest of the queue can move again
        #expect(try await local.fetchDevices().isEmpty)
    }

    @Test func test_connectionErrors_neverCountTowardTheRetryLimit() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)

        for _ in 0 ... DeviceRepository.maxFailedAttempts {
            _ = await repository.syncPendingChanges()
        }

        let operation = try #require(try await local.pendingOperations().first)
        #expect(operation.failedAttempts == 0)
        #expect(!operation.mayHaveBeenApplied)
    }

    // MARK: Timeouts

    @Test func test_aQueuedCreateThatTimedOut_isFoundOnTheServerInsteadOfSentAgain() async throws {
        await goOffline()
        let queued = try await repository.create(Fixture.videoDraft)
        try await repository.setFavorite(true, deviceID: queued.id)
        await remote.setCreate(.failure(.timeout)) // the server created it, but the answer never came
        #expect(await repository.syncPendingChanges().error == .timeout)
        #expect(try await local.pendingOperations().first?.mayHaveBeenApplied == true)

        let onServer = Device(id: "srv-1", name: "Nova câmera", details: Fixture.videoDraft.details)
        await remote.set(.video, .success([Fixture.camera, onServer]))
        await remote.setCreate(.failure(.conflict)) // what sending it again would get: same serial number
        let outcome = await repository.syncPendingChanges()

        #expect(outcome == SyncOutcome(report: SyncReport(syncedCount: 1)))
        #expect(await remote.calls.suffix(1) == ["fetch video"]) // looked it up, didn't create it twice
        let device = try #require(try await local.device(id: "srv-1"))
        #expect(device.isFavorite) // the favorite follows the server id
        #expect(!device.isPendingSync)
    }

    @Test func test_aQueuedCreateThatTimedOut_andIsNotOnTheServer_isSentAgain() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        await remote.setCreate(.failure(.timeout))
        _ = await repository.syncPendingChanges()

        await remote.set(.video, .success([Fixture.camera])) // no device with that serial number
        await remote.setCreate(.success(Device(id: "srv-1", name: "Nova câmera", details: Fixture.videoDraft.details)))
        let outcome = await repository.syncPendingChanges()

        #expect(outcome.report.syncedCount == 1)
        #expect(await remote.calls.suffix(2) == ["fetch video", "create Nova câmera"])
    }

    @Test func test_refreshWhenTheQueueTimesOut_doesNotFetch() async throws {
        await goOffline()
        _ = try await repository.create(Fixture.videoDraft)
        await remote.setCreate(.failure(.timeout))

        #expect(await repository.refresh().error == .timeout)
        #expect(await remote.calls.filter { $0.hasPrefix("fetch") }.isEmpty)
    }

    @Test func test_aCreateTheServerAcceptedButThatCouldNotBeSaved_isLookedUpInsteadOfSentAgain() async throws {
        let store = FailingCompleteCreateStore(wrapping: local)
        let repository = DeviceRepository(service: remote, localStore: store, clock: ClockMock(), idGenerator: IDGeneratorMock())
        await goOffline()
        let queued = try await repository.create(Fixture.videoDraft)
        let onServer = Device(id: "srv-1", name: "Nova câmera", details: Fixture.videoDraft.details)
        await remote.setCreate(.success(onServer))

        #expect(await repository.syncPendingChanges().error == .storage) // created on the server, not saved here
        #expect(try await local.pendingOperations().first?.mayHaveBeenApplied == true)
        #expect(try await firstValue(of: repository.deviceStream(id: queued.id))?.id == queued.id) // id not swapped

        await remote.set(.video, .success([onServer]))
        let outcome = await repository.syncPendingChanges()

        #expect(outcome.report.syncedCount == 1)
        #expect(await remote.calls.filter { $0.hasPrefix("create") }.count == 2) // offline try + accepted one, no third
        #expect(try await local.fetchDevices().map(\.id) == ["srv-1"])
    }

    // MARK: Temporary ids

    @Test func test_deviceStream_keepsFollowingADeviceCreatedOfflineAfterItSyncs() async throws {
        await goOffline()
        let queued = try await repository.create(Fixture.videoDraft)
        let stream = repository.deviceStream(id: queued.id) // e.g. Informações opened on the offline device
        #expect(try await firstValue(of: stream)?.id == queued.id)

        await remote.setCreate(.success(Device(id: "srv-1", name: "Nova câmera", details: Fixture.videoDraft.details)))
        _ = await repository.syncPendingChanges()

        #expect(try await firstValue(of: stream)?.id == "srv-1") // not nil: the screen stays open
    }

    @Test func test_changesToATemporaryIdAfterItSynced_goToTheServerId() async throws {
        await goOffline()
        let queued = try await repository.create(Fixture.videoDraft) // the edit form opened with this value
        await remote.setCreate(.success(Device(id: "srv-1", name: "Nova câmera", details: Fixture.videoDraft.details)))
        _ = await repository.syncPendingChanges()

        await remote.setUpdate(.success(Device(id: "srv-1", name: "Renomeada", details: Fixture.videoDraft.details)))
        let renamed = DeviceDraft(name: "Renomeada", details: Fixture.videoDraft.details)
        let updated = try await repository.update(id: queued.id, with: renamed)
        try await repository.setFavorite(true, deviceID: queued.id)

        #expect(updated.id == "srv-1")
        #expect(await remote.calls.last == "update srv-1")
        #expect(try await local.device(id: "srv-1")?.isFavorite == true)
        #expect(try await local.fetchDevices().map(\.id) == ["srv-1"])
    }
}
