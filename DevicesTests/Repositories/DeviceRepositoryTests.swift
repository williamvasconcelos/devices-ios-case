@testable import Devices
import Testing

/// Repository rules with a fake server and a real (in-memory) Core Data store.
struct DeviceRepositoryTests {
    let remote = DeviceServiceMock()
    let local: DeviceLocalStore
    let repository: DeviceRepository

    init() throws {
        local = try DeviceLocalStore(storeType: .inMemory)
        repository = DeviceRepository(service: remote, localStore: local, clock: ClockMock(), idGenerator: IDGeneratorMock())
    }

    // MARK: Refresh

    @Test func test_refreshStoresBothKinds() async throws {
        await remote.set(.video, .success([Fixture.camera]))
        await remote.set(.alarm, .success([Fixture.alarm]))
        try await repository.refresh()
        #expect(try await Set(local.fetchDevices().map(\.id)) == ["v1", "a1"])
    }

    @Test func test_refreshKeepsFavorites() async throws {
        await remote.set(.video, .success([Fixture.camera]))
        try await repository.refresh()
        try await repository.setFavorite(true, deviceID: "v1")

        try await repository.refresh()

        #expect(try await local.device(id: "v1")?.isFavorite == true)
    }

    @Test func test_offlineRefreshKeepsLastSyncedDataAndReportsOffline() async throws {
        await remote.set(.video, .success([Fixture.camera]))
        await remote.set(.alarm, .success([Fixture.alarm]))
        try await repository.refresh()

        await remote.set(.video, .failure(.offline))
        await remote.set(.alarm, .failure(.offline))
        await #expect(throws: DeviceError.offline) { try await repository.refresh() }

        #expect(try await Set(local.fetchDevices().map(\.id)) == ["v1", "a1"])
    }

    @Test func test_partialFailureStillSyncsTheOtherKind() async throws {
        try await local.upsert(Fixture.camera) // stale local video
        await remote.set(.video, .failure(.timeout))
        await remote.set(.alarm, .success([Fixture.alarm]))

        await #expect(throws: DeviceError.timeout) { try await repository.refresh() }

        // Alarm synced; the video list wasn't touched because its request failed.
        #expect(try await Set(local.fetchDevices().map(\.id)) == ["v1", "a1"])
    }

    // MARK: Writes

    @Test func test_createSavesTheServerResultLocally() async throws {
        let fromServer = Device(id: "new", name: "Nova câmera", details: Fixture.videoDraft.details)
        await remote.setCreate(.success(fromServer))

        let created = try await repository.create(Fixture.videoDraft)

        #expect(created == fromServer)
        #expect(try await local.device(id: "new") == fromServer)
    }

    @Test func test_failedCreateWritesNothing() async throws {
        await remote.setCreate(.failure(.conflict))
        await #expect(throws: DeviceError.conflict) { try await repository.create(Fixture.videoDraft) }
        #expect(try await local.fetchDevices().isEmpty)
    }

    @Test func test_invalidDraftNeverReachesTheServer() async throws {
        let invalid = DeviceDraft(name: "", details: .alarm(AlarmInfo(macAddress: "xyz", password: "1")))
        await #expect(throws: DeviceError.invalidData([])) { try await repository.create(invalid) }
        #expect(await remote.calls.isEmpty)
    }

    @Test func test_updateKeepsTheFavoriteFlag() async throws {
        try await local.upsert(Fixture.camera)
        try await local.setFavorite(true, deviceID: "v1")
        var renamed = Fixture.camera
        renamed.name = "Nova câmera"
        await remote.setUpdate(.success(renamed))

        let updated = try await repository.update(id: "v1", with: Fixture.videoDraft)

        #expect(updated.name == "Nova câmera")
        #expect(updated.isFavorite)
    }

    @Test func test_deleteRemovesLocallyAfterServerSuccess() async throws {
        try await local.upsert(Fixture.alarm)
        try await repository.delete(Fixture.alarm)
        #expect(await remote.calls == ["delete a1"])
        #expect(try await local.fetchDevices().isEmpty)
    }

    @Test func test_deleteOfDeviceAlreadyGoneOnServerStillRemovesLocally() async throws {
        try await local.upsert(Fixture.alarm)
        await remote.setDeleteError(.notFound)
        try await repository.delete(Fixture.alarm)
        #expect(try await local.fetchDevices().isEmpty)
    }

    /// A timeout may mean the server did receive the request, so it isn't queued (no risk of applying it twice):
    /// the user sees the error and the device stays. (Offline deletes are queued; see OfflineRepositoryTests.)
    @Test func test_failedDeleteKeepsTheDevice() async throws {
        try await local.upsert(Fixture.alarm)
        await remote.setDeleteError(.timeout)
        await #expect(throws: DeviceError.timeout) { try await repository.delete(Fixture.alarm) }
        #expect(try await local.fetchDevices() == [Fixture.alarm])
    }

    @Test func test_favoritesNeverCallTheServer() async throws {
        try await local.upsert(Fixture.camera)
        try await repository.setFavorite(true, deviceID: "v1")
        try await repository.setFavorite(false, deviceID: "v1")
        #expect(await remote.calls.isEmpty)
    }

    // MARK: Streams

    @Test func test_deviceStreamFollowsOneDeviceUntilItIsDeleted() async throws {
        try await local.upsert(Fixture.camera)
        let stream = repository.deviceStream(id: "v1")
        #expect(try await firstValue(of: stream)?.name == "Câmera Garagem")

        try await local.setFavorite(true, deviceID: "v1")
        #expect(try await firstValue(of: stream)?.isFavorite == true)

        try await local.deleteDevice(id: "v1")
        #expect(try await firstValue(of: stream) == nil)
    }
}
