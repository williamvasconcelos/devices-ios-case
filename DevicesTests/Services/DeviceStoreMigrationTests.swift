import CoreData
@testable import Devices
import Foundation
import Testing

/// A store written by an older model version must open with the current one and keep what exists only on this
/// phone: favorites and unsent offline changes. Uses a real SQLite file, because migration only happens on disk.
struct DeviceStoreMigrationTests {
    @Test func test_storeFromVersion1_opensWithTheCurrentModelAndKeepsLocalData() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "migration-\(UUID().uuidString).sqlite")
        defer { removeStoreFiles(at: url) }
        try writeVersion1Store(at: url)

        let store = try DeviceLocalStore(storeType: .persistent, url: url)

        let device = try await store.device(id: "v1")
        #expect(device?.name == "Câmera Garagem")
        #expect(device?.isFavorite == true)
        #expect(device?.isPendingSync == true)
        let operations = try await store.pendingOperations()
        #expect(operations.map(\.deviceID) == ["v1"])
        #expect(operations.first?.revision == 2)
        #expect(operations.first?.failedAttempts == 0) // added in version 2, filled with its default
        #expect(operations.first?.mayHaveBeenApplied == false)
    }

    /// Writes rows the way version 1 of the model (the first one shipped) stored them.
    private func writeVersion1Store(at url: URL) throws {
        let modelURL = DeviceStoreModel.compiledModelURL.appending(path: "DeviceStore.mom")
        let model = try #require(NSManagedObjectModel(contentsOf: modelURL))
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
        let store = try coordinator.addPersistentStore(type: .sqlite, at: url)
        let context = NSManagedObjectContext(.privateQueue)
        context.persistentStoreCoordinator = coordinator
        try context.performAndWait {
            let device = NSEntityDescription.insertNewObject(forEntityName: "DeviceRecord", into: context)
            device.setValuesForKeys([
                "id": "v1", "kind": "video", "name": "Câmera Garagem",
                "serial": "ABCDE12345678", "username": "admin", "password": "1234"
            ])
            let favorite = NSEntityDescription.insertNewObject(forEntityName: "FavoriteRecord", into: context)
            favorite.setValue("v1", forKey: "deviceID")
            let operation = NSEntityDescription.insertNewObject(forEntityName: "PendingOperationRecord", into: context)
            operation.setValuesForKeys([
                "deviceID": "v1", "action": "update", "kind": "video", "name": "Câmera Garagem",
                "serial": "ABCDE12345678", "username": "admin", "password": "1234",
                "createdAt": Date(timeIntervalSince1970: 1_800_000_000), "revision": Int64(2)
            ])
            try context.save()
        }
        try coordinator.remove(store)
    }

    private func removeStoreFiles(at url: URL) {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(at: URL(fileURLWithPath: url.path + suffix))
        }
    }
}
