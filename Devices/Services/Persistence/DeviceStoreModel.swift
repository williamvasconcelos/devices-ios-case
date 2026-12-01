import CoreData

/// The Core Data model, versioned in `DeviceStore.xcdatamodeld`: one `.xcdatamodel` per schema version, the
/// current one marked in the bundle. Opening an older store migrates it with an inferred (lightweight) mapping,
/// so favorites and the offline queue survive app updates.
///
/// Three entities on purpose:
/// - `DeviceRecord` mirrors the server. Sync can freely insert, update and delete these rows.
/// - `FavoriteRecord` holds only device ids marked as favorite. It is local-only and sync never writes to it,
///   which is how favorites survive every refresh (see README → "Favoritos e sincronização").
/// - `PendingOperationRecord` is the outbox: at most one queued offline change per device.
///
/// Changing the schema: add a model version (Editor → Add Model Version), make it current, never edit a version
/// that already shipped, and add a migration test like the ones in `DeviceStoreMigrationTests`.
enum DeviceStoreModel {
    static let name = "DeviceStore"

    /// Loaded once and shared: several containers using different model instances for the same entities
    /// confuse Core Data. It is never mutated after loading, so sharing it across threads is safe.
    nonisolated(unsafe) static let shared: NSManagedObjectModel = {
        guard let model = NSManagedObjectModel(contentsOf: compiledModelURL) else {
            fatalError("\(name).momd is missing from the app bundle: check that the .xcdatamodeld is in the target")
        }
        return model
    }()

    /// The compiled `.momd` folder, with one `.mom` per version.
    static var compiledModelURL: URL {
        Bundle(for: DeviceLocalStore.self).bundleURL.appending(path: "\(name).momd")
    }
}
