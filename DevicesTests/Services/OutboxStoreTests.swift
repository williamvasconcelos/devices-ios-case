@testable import Devices
import Testing

/// Outbox persistence in a real Core Data store.
struct OutboxStoreTests {
    let store: DeviceLocalStore

    init() throws {
        store = try DeviceLocalStore(storeType: .inMemory)
    }

    private let local = Device(id: "local-1", name: "Offline", details: Fixture.videoDraft.details)

    @Test func test_queuedOperationsComeBackInOrderAndMerged() async throws {
        try await store.enqueue(PendingOperation(deviceID: "a", action: .update(Fixture.videoDraft)))
        try await store.enqueue(PendingOperation(deviceID: "b", action: .delete(.alarm)))
        try await store.enqueue(PendingOperation(deviceID: "a", action: .delete(.video)))

        let operations = try await store.pendingOperations()
        #expect(operations.map(\.deviceID) == ["a", "b"])
        #expect(operations.first?.action == .delete(.video))
        #expect(operations.first?.revision == 1)
    }

    @Test func test_roundTripsAlarmDrafts() async throws {
        try await store.enqueue(PendingOperation(deviceID: "x", action: .create(Fixture.alarmDraft)))
        #expect(try await store.pendingOperations().first?.action == .create(Fixture.alarmDraft))
    }

    @Test func test_devicesWithQueuedChangesAreFlaggedPending() async throws {
        try await store.upsert(Fixture.camera)
        try await store.enqueue(PendingOperation(deviceID: "v1", action: .update(Fixture.videoDraft)))
        #expect(try await store.device(id: "v1")?.isPendingSync == true)
    }

    @Test func test_syncNeverOverwritesOrDeletesDevicesWithQueuedChanges() async throws {
        try await store.upsert(local)
        try await store.enqueue(PendingOperation(deviceID: local.id, action: .create(Fixture.videoDraft)))
        var edited = Fixture.camera
        edited.name = "Editada offline"
        try await store.upsert(edited)
        try await store.enqueue(PendingOperation(deviceID: "v1", action: .update(Fixture.videoDraft)))

        try await store.replaceDevices(ofKind: .video, with: [Fixture.camera]) // server: old name, no local device

        let names = try await Set(store.fetchDevices().map(\.name))
        #expect(names == ["Offline", "Editada offline"])
    }

    @Test func test_completeCreateSwapsTheIdAndKeepsTheFavorite() async throws {
        try await store.upsert(local)
        try await store.enqueue(PendingOperation(deviceID: local.id, action: .create(Fixture.videoDraft)))
        try await store.setFavorite(true, deviceID: local.id)
        let created = Device(id: "server-1", name: "Offline", details: Fixture.videoDraft.details)

        try await store.completeCreate(localID: local.id, created: created, revision: 0)

        let devices = try await store.fetchDevices()
        #expect(devices.map(\.id) == ["server-1"])
        #expect(devices.first?.isFavorite == true)
        #expect(devices.first?.isPendingSync == false)
        #expect(try await store.pendingOperations().isEmpty)
    }

    @Test func test_editDuringCreateBecomesAnUpdateOfTheRealId() async throws {
        try await store.upsert(local)
        try await store.enqueue(PendingOperation(deviceID: local.id, action: .create(Fixture.videoDraft)))
        // While the POST (revision 0) is in flight, the user edits the device:
        let newer = DeviceDraft(name: "Renomeada", details: Fixture.videoDraft.details)
        try await store.enqueue(PendingOperation(deviceID: local.id, action: .update(newer)))
        try await store.upsert(Device(id: local.id, name: "Renomeada", details: newer.details))

        try await store.completeCreate(
            localID: local.id, created: Device(id: "server-1", name: "Offline", details: Fixture.videoDraft.details), revision: 0
        )

        #expect(try await store.pendingOperations().map(\.action) == [.update(newer)])
        #expect(try await store.pendingOperations().map(\.deviceID) == ["server-1"])
        #expect(try await store.device(id: "server-1")?.name == "Renomeada")
    }

    @Test func test_editedCreateWhoseLocalRowIsMissingIsRebuiltFromTheQueue() async throws {
        // App killed between queueing and saving the row, then the user's edit was merged (revision 1).
        try await store.enqueue(PendingOperation(deviceID: local.id, action: .create(Fixture.videoDraft)))
        try await store.enqueue(PendingOperation(deviceID: local.id, action: .update(Fixture.videoDraft)))

        try await store.completeCreate(localID: local.id, created: Fixture.camera, revision: 0)

        let device = try #require(try await store.device(id: Fixture.camera.id))
        #expect(device.name == Fixture.videoDraft.name)
        #expect(device.isPendingSync)
    }

    @Test func test_deleteDuringCreateQueuesDeleteOfTheRealId() async throws {
        try await store.upsert(local)
        try await store.enqueue(PendingOperation(deviceID: local.id, action: .create(Fixture.videoDraft)))
        try await store.enqueue(PendingOperation(deviceID: local.id, action: .delete(.video))) // cancels the create
        try await store.deleteDevice(id: local.id)

        try await store.completeCreate(
            localID: local.id, created: Device(id: "server-1", name: "Offline", details: Fixture.videoDraft.details), revision: 0
        )

        #expect(try await store.pendingOperations().map(\.action) == [.delete(.video)])
        #expect(try await store.fetchDevices().isEmpty)
    }

    @Test func test_completeOperationIgnoresStaleRevision() async throws {
        try await store.enqueue(PendingOperation(deviceID: "v1", action: .update(Fixture.videoDraft)))
        try await store.enqueue(PendingOperation(deviceID: "v1", action: .update(Fixture.videoDraft))) // revision 1
        try await store.completeOperation(deviceID: "v1", revision: 0, serverDevice: Fixture.camera)
        #expect(try await store.pendingOperations().count == 1)
        #expect(try await store.device(id: "v1") == nil) // stale server data not written
        try await store.completeOperation(deviceID: "v1", revision: 1, serverDevice: Fixture.camera)
        #expect(try await store.pendingOperations().isEmpty)
        #expect(try await store.device(id: "v1") == Fixture.camera)
    }

    @Test func test_recordFailedAttemptSavesTheBookkeepingOfTheSameRevisionOnly() async throws {
        try await store.enqueue(PendingOperation(deviceID: "local-1", action: .create(Fixture.videoDraft)))
        var failed = try #require(try await store.pendingOperations().first)
        failed.failedAttempts = 2
        failed.mayHaveBeenApplied = true

        try await store.recordFailedAttempt(failed)
        #expect(try await store.pendingOperations() == [failed])

        try await store.enqueue(PendingOperation(deviceID: "local-1", action: .update(Fixture.videoDraft))) // edited
        var stale = failed
        stale.failedAttempts = 3
        try await store.recordFailedAttempt(stale) // the attempt was for the previous revision
        #expect(try await store.pendingOperations().first?.failedAttempts == 0) // the edit starts over
    }
}
