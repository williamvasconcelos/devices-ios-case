@testable import Devices
import Testing

/// Integration tests against a real Core Data SQLite store (at /dev/null).
struct DeviceLocalStoreTests {
    let store: DeviceLocalStore

    init() throws {
        store = try DeviceLocalStore(storeType: .inMemory)
    }

    @Test func test_startsEmpty() async throws {
        #expect(try await store.fetchDevices().isEmpty)
    }

    @Test func test_upsertInsertsThenUpdates() async throws {
        try await store.upsert(Fixture.camera)
        var renamed = Fixture.camera
        renamed.name = "Câmera Portão"
        try await store.upsert(renamed)

        #expect(try await store.fetchDevices() == [renamed])
    }

    @Test func test_devicesAreSortedByNameNaturally() async throws {
        let ten = Device(id: "x10", name: "Câmera 10", details: Fixture.camera.details)
        let two = Device(id: "x2", name: "Câmera 2", details: Fixture.camera.details)
        try await store.upsert(ten)
        try await store.upsert(two)
        #expect(try await store.fetchDevices().map(\.id) == ["x2", "x10"])
    }

    @Test func test_replaceSyncsOnlyThatKind() async throws {
        try await store.upsert(Fixture.camera)
        try await store.upsert(Fixture.alarm)

        try await store.replaceDevices(ofKind: .video, with: [Fixture.camera2])

        #expect(try await Set(store.fetchDevices().map(\.id)) == ["v2", "a1"])
    }

    @Test func test_favoritesSurviveASyncThatUpdatesTheDevice() async throws {
        try await store.replaceDevices(ofKind: .video, with: [Fixture.camera])
        try await store.setFavorite(true, deviceID: Fixture.camera.id)

        var fromServer = Fixture.camera
        fromServer.name = "Renomeada no servidor"
        fromServer.isFavorite = false // the server knows nothing about favorites
        try await store.replaceDevices(ofKind: .video, with: [fromServer])

        let device = try #require(try await store.device(id: Fixture.camera.id))
        #expect(device.name == "Renomeada no servidor")
        #expect(device.isFavorite)
    }

    @Test func test_upsertNeverChangesTheFavoriteFlag() async throws {
        try await store.upsert(Fixture.alarm)
        try await store.setFavorite(true, deviceID: Fixture.alarm.id)
        try await store.upsert(Fixture.alarm) // isFavorite == false in the value
        #expect(try await store.device(id: Fixture.alarm.id)?.isFavorite == true)
    }

    @Test func test_deviceRemovedOnServerTakesItsFavoriteWithIt() async throws {
        try await store.replaceDevices(ofKind: .video, with: [Fixture.camera])
        try await store.setFavorite(true, deviceID: Fixture.camera.id)
        try await store.replaceDevices(ofKind: .video, with: [])

        // If a device with the same id ever came back, it must not inherit a stale favorite.
        try await store.upsert(Fixture.camera)
        #expect(try await store.device(id: Fixture.camera.id)?.isFavorite == false)
    }

    @Test func test_toggleFavoriteIsIdempotent() async throws {
        try await store.upsert(Fixture.camera)
        try await store.setFavorite(true, deviceID: Fixture.camera.id)
        try await store.setFavorite(true, deviceID: Fixture.camera.id)
        #expect(try await store.device(id: Fixture.camera.id)?.isFavorite == true)
        try await store.setFavorite(false, deviceID: Fixture.camera.id)
        try await store.setFavorite(false, deviceID: Fixture.camera.id)
        #expect(try await store.device(id: Fixture.camera.id)?.isFavorite == false)
    }

    @Test func test_deleteRemovesDeviceAndFavorite() async throws {
        try await store.upsert(Fixture.camera)
        try await store.setFavorite(true, deviceID: Fixture.camera.id)
        try await store.deleteDevice(id: Fixture.camera.id)
        #expect(try await store.fetchDevices().isEmpty)
        try await store.upsert(Fixture.camera)
        #expect(try await store.device(id: Fixture.camera.id)?.isFavorite == false)
    }

    @Test func test_keepsKindSpecificFields() async throws {
        try await store.upsert(Fixture.camera)
        try await store.upsert(Fixture.alarm)
        #expect(try await store.device(id: "v1") == Fixture.camera)
        #expect(try await store.device(id: "a1") == Fixture.alarm)
    }

    @Test func test_streamEmitsInitialValueThenChanges() async throws {
        try await store.upsert(Fixture.camera)
        let stream = store.devicesStream()

        let initial = try await firstValue(of: stream)
        #expect(initial.map(\.id) == ["v1"])

        try await store.setFavorite(true, deviceID: "v1")
        let afterFavorite = try await firstValue(of: stream) { $0.first?.isFavorite == true }
        #expect(afterFavorite.count == 1)

        try await store.upsert(Fixture.alarm)
        let afterInsert = try await firstValue(of: stream) { $0.count == 2 }
        #expect(Set(afterInsert.map(\.id)) == ["v1", "a1"])
    }

    @Test func test_streamIgnoresOtherStores() async throws {
        let other = try DeviceLocalStore(storeType: .inMemory)
        let stream = store.devicesStream()
        _ = try await firstValue(of: stream) // initial (empty)

        try await other.upsert(Fixture.camera)
        await #expect(throws: TimeoutError.self) {
            _ = try await firstValue(of: stream, timeout: .milliseconds(400)) { !$0.isEmpty }
        }
    }
}
