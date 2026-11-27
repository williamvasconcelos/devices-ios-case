@testable import Data
import Domain
import Testing

/// Repository rules with a fake server and a real (in-memory) Core Data store.
struct DefaultDeviceRepositoryTests {
    let remote = FakeRemote()
    let local: CoreDataDevicesStore
    let repository: DefaultDeviceRepository

    init() throws {
        local = try CoreDataDevicesStore(storeType: .inMemory)
        repository = DefaultDeviceRepository(remote: remote, local: local)
    }

    // MARK: Refresh

    @Test func refreshStoresBothKinds() async throws {
        await remote.set(.video, .success([Fixture.camera]))
        await remote.set(.alarm, .success([Fixture.alarm]))
        try await repository.refresh()
        #expect(try await Set(local.fetchDevices().map(\.id)) == ["v1", "a1"])
    }

    @Test func refreshKeepsFavorites() async throws {
        await remote.set(.video, .success([Fixture.camera]))
        try await repository.refresh()
        try await repository.setFavorite(true, deviceID: "v1")

        try await repository.refresh()

        #expect(try await local.device(id: "v1")?.isFavorite == true)
    }

    @Test func offlineRefreshKeepsLastSyncedDataAndReportsOffline() async throws {
        await remote.set(.video, .success([Fixture.camera]))
        await remote.set(.alarm, .success([Fixture.alarm]))
        try await repository.refresh()

        await remote.set(.video, .failure(.offline))
        await remote.set(.alarm, .failure(.offline))
        await #expect(throws: DeviceError.offline) { try await repository.refresh() }

        #expect(try await Set(local.fetchDevices().map(\.id)) == ["v1", "a1"])
    }

    @Test func partialFailureStillSyncsTheOtherKind() async throws {
        try await local.upsert(Fixture.camera) // stale local video
        await remote.set(.video, .failure(.timeout))
        await remote.set(.alarm, .success([Fixture.alarm]))

        await #expect(throws: DeviceError.timeout) { try await repository.refresh() }

        // Alarm synced; the video list wasn't touched because its request failed.
        #expect(try await Set(local.fetchDevices().map(\.id)) == ["v1", "a1"])
    }

    // MARK: Writes

    @Test func createSavesTheServerResultLocally() async throws {
        let fromServer = Device(id: "new", name: "Nova câmera", details: Fixture.videoDraft.details)
        await remote.setCreate(.success(fromServer))

        let created = try await repository.create(Fixture.videoDraft)

        #expect(created == fromServer)
        #expect(try await local.device(id: "new") == fromServer)
    }

    @Test func failedCreateWritesNothing() async throws {
        await remote.setCreate(.failure(.conflict))
        await #expect(throws: DeviceError.conflict) { try await repository.create(Fixture.videoDraft) }
        #expect(try await local.fetchDevices().isEmpty)
    }

    @Test func invalidDraftNeverReachesTheServer() async throws {
        let invalid = DeviceDraft(name: "", details: .alarm(AlarmInfo(macAddress: "xyz", password: "1")))
        await #expect(throws: DeviceError.invalidData([])) { try await repository.create(invalid) }
        #expect(await remote.calls.isEmpty)
    }

    @Test func updateKeepsTheFavoriteFlag() async throws {
        try await local.upsert(Fixture.camera)
        try await local.setFavorite(true, deviceID: "v1")
        var renamed = Fixture.camera
        renamed.name = "Nova câmera"
        await remote.setUpdate(.success(renamed))

        let updated = try await repository.update(id: "v1", with: Fixture.videoDraft)

        #expect(updated.name == "Nova câmera")
        #expect(updated.isFavorite)
    }

    @Test func deleteRemovesLocallyAfterServerSuccess() async throws {
        try await local.upsert(Fixture.alarm)
        try await repository.delete(Fixture.alarm)
        #expect(await remote.calls == ["delete a1"])
        #expect(try await local.fetchDevices().isEmpty)
    }

    @Test func deleteOfDeviceAlreadyGoneOnServerStillRemovesLocally() async throws {
        try await local.upsert(Fixture.alarm)
        await remote.setDeleteError(.notFound)
        try await repository.delete(Fixture.alarm)
        #expect(try await local.fetchDevices().isEmpty)
    }

    /// A timeout may mean the server did receive the request, so it isn't queued (no risk of applying it twice):
    /// the user sees the error and the device stays. (Offline deletes are queued; see OfflineRepositoryTests.)
    @Test func failedDeleteKeepsTheDevice() async throws {
        try await local.upsert(Fixture.alarm)
        await remote.setDeleteError(.timeout)
        await #expect(throws: DeviceError.timeout) { try await repository.delete(Fixture.alarm) }
        #expect(try await local.fetchDevices() == [Fixture.alarm])
    }

    @Test func favoritesNeverCallTheServer() async throws {
        try await local.upsert(Fixture.camera)
        try await repository.setFavorite(true, deviceID: "v1")
        try await repository.setFavorite(false, deviceID: "v1")
        #expect(await remote.calls.isEmpty)
    }

    // MARK: Streams

    @Test func deviceStreamFollowsOneDeviceUntilItIsDeleted() async throws {
        try await local.upsert(Fixture.camera)
        let stream = repository.deviceStream(id: "v1")
        #expect(try await firstValue(of: stream)?.name == "Câmera Garagem")

        try await local.setFavorite(true, deviceID: "v1")
        #expect(try await firstValue(of: stream)?.isFavorite == true)

        try await local.deleteDevice(id: "v1")
        #expect(try await firstValue(of: stream) == nil)
    }
}
