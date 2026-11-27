import CoreData
import Domain

/// Core Data implementation of `DevicesLocalDataSource`.
///
/// Concurrency: managed objects never leave their context. Writes go through one private-queue context
/// (so they are serialized), reads use short-lived background contexts, and only `Sendable` `Device`
/// values cross threads. That is what makes the `@unchecked Sendable` below safe.
public final class CoreDataDevicesStore: DevicesLocalDataSource, @unchecked Sendable {
    private let container: NSPersistentContainer
    private let writeContext: NSManagedObjectContext

    public enum StoreType: Sendable {
        /// SQLite file in Application Support. Survives app restarts.
        case persistent
        /// SQLite at /dev/null: same behavior as the real store (constraints included), nothing on disk. For tests.
        case inMemory
    }

    public init(storeType: StoreType = .persistent) throws {
        container = NSPersistentContainer(name: "Devices", managedObjectModel: DeviceStoreModel.shared)
        let description = NSPersistentStoreDescription()
        description.type = NSSQLiteStoreType
        switch storeType {
        case .persistent:
            description.url = NSPersistentContainer.defaultDirectoryURL().appending(path: "Devices.sqlite")
        case .inMemory:
            description.url = URL(fileURLWithPath: "/dev/null")
        }
        description.shouldAddStoreAsynchronously = false
        container.persistentStoreDescriptions = [description]

        var loadError = Self.load(container)
        if let error = loadError as NSError?, Self.isIncompatibleSchema(error), storeType == .persistent,
           let url = description.url {
            // The schema is built in code without versions, so an older store can't be migrated. The server is the
            // source of truth for devices, so the store is rebuilt and refilled on the next sync. Favorites and
            // unsent offline changes from the old schema are lost — acceptable before the first release
            // (see README → Pendências).
            try container.persistentStoreCoordinator.destroyPersistentStore(at: url, type: .sqlite)
            loadError = Self.load(container)
        }
        if let loadError {
            throw loadError
        }

        writeContext = container.newBackgroundContext()
        writeContext.mergePolicy = NSMergePolicy(merge: .mergeByPropertyObjectTrumpMergePolicyType)
    }

    /// Only a schema mismatch justifies rebuilding the store. Other errors (disk full, file protection while the
    /// device is locked) are thrown, so user data is never wiped by a transient problem.
    private static func isIncompatibleSchema(_ error: NSError) -> Bool {
        error.domain == NSCocoaErrorDomain && [
            NSPersistentStoreIncompatibleVersionHashError, NSPersistentStoreIncompatibleSchemaError,
            NSMigrationError, NSMigrationMissingSourceModelError, NSMigrationMissingMappingModelError
        ].contains(error.code)
    }

    private static func load(_ container: NSPersistentContainer) -> Error? {
        guard container.persistentStoreCoordinator.persistentStores.isEmpty else { return nil }
        var loadError: Error?
        container.loadPersistentStores { _, error in loadError = error }
        return loadError
    }

    // MARK: Reads

    public func devicesStream() -> AsyncStream<[Device]> {
        // Every save on this store's coordinator triggers a refetch. Triggers are coalesced (newest wins) and
        // consumed by a single loop, so emissions are ordered and a burst of saves causes one refetch.
        let (triggers, trigger) = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let coordinatorID = ObjectIdentifier(container.persistentStoreCoordinator)
        let observer = ObserverToken(NotificationCenter.default.addObserver(
            forName: .NSManagedObjectContextDidSave, object: nil, queue: nil
        ) { notification in
            guard let context = notification.object as? NSManagedObjectContext,
                  let coordinator = context.persistentStoreCoordinator,
                  ObjectIdentifier(coordinator) == coordinatorID else { return }
            trigger.yield()
        })
        trigger.yield() // initial value

        return AsyncStream { continuation in
            let task = Task { [weak self] in
                for await _ in triggers {
                    guard let self, !Task.isCancelled else { break }
                    if let devices = try? await fetchDevices() {
                        continuation.yield(devices)
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in
                task.cancel()
                trigger.finish()
                NotificationCenter.default.removeObserver(observer.value)
            }
        }
    }

    public func device(id: String) async throws -> Device? {
        try await container.performBackgroundTask { context in
            let flags = try Self.flags(in: context)
            return try Self.deviceRecord(id: id, in: context).flatMap { Self.makeDevice(from: $0, flags: flags) }
        }
    }

    func fetchDevices() async throws -> [Device] {
        try await container.performBackgroundTask { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: DeviceStoreModel.Device.entity)
            request.sortDescriptors = [
                NSSortDescriptor(
                    key: DeviceStoreModel.Device.name,
                    ascending: true,
                    selector: #selector(NSString.localizedStandardCompare(_:))
                ),
                NSSortDescriptor(key: DeviceStoreModel.Device.id, ascending: true)
            ]
            let flags = try Self.flags(in: context)
            return try context.fetch(request).compactMap { Self.makeDevice(from: $0, flags: flags) }
        }
    }

    // MARK: Writes

    public func replaceDevices(ofKind kind: DeviceKind, with remote: [Device]) async throws {
        try await write { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: DeviceStoreModel.Device.entity)
            request.predicate = NSPredicate(format: "%K == %@", DeviceStoreModel.Device.kind, kind.rawValue)
            var existing = try Dictionary(
                context.fetch(request).map { ($0.value(forKey: DeviceStoreModel.Device.id) as? String ?? "", $0) },
                uniquingKeysWith: { first, _ in first }
            )
            // Devices with a queued offline change keep their local state until that change is sent.
            let pending = try Self.pendingDeviceIDs(in: context)
            for device in remote where device.kind == kind && !pending.contains(device.id) {
                let record = existing.removeValue(forKey: device.id) ?? Self.insertDeviceRecord(in: context)
                Self.apply(device, to: record)
            }
            // Gone from the server: drop the row and its favorite mark.
            for (id, record) in existing where !pending.contains(id) {
                context.delete(record)
                try Self.deleteFavorite(deviceID: id, in: context)
            }
        }
    }

    public func upsert(_ device: Device) async throws {
        try await write { context in
            let record = try Self.deviceRecord(id: device.id, in: context) ?? Self.insertDeviceRecord(in: context)
            Self.apply(device, to: record)
        }
    }

    public func deleteDevice(id: String) async throws {
        try await write { context in
            if let record = try Self.deviceRecord(id: id, in: context) {
                context.delete(record)
            }
            try Self.deleteFavorite(deviceID: id, in: context)
        }
    }

    public func setFavorite(_ isFavorite: Bool, deviceID: String) async throws {
        try await write { context in
            let isMarked = try Self.favoriteRecord(deviceID: deviceID, in: context) != nil
            if isFavorite, !isMarked {
                let record = NSEntityDescription.insertNewObject(forEntityName: DeviceStoreModel.Favorite.entity, into: context)
                record.setValue(deviceID, forKey: DeviceStoreModel.Favorite.deviceID)
            } else if !isFavorite {
                try Self.deleteFavorite(deviceID: deviceID, in: context)
            }
        }
    }

    // MARK: - Helpers (run inside a context's queue)

    func read<T: Sendable>(_ block: @escaping @Sendable (NSManagedObjectContext) throws -> T) async throws -> T {
        try await container.performBackgroundTask(block)
    }

    func write(_ block: @escaping @Sendable (NSManagedObjectContext) throws -> Void) async throws {
        let context = writeContext
        try await context.perform {
            defer { context.reset() }
            try block(context)
            if context.hasChanges {
                try context.save()
            }
        }
    }

    static func insertDeviceRecord(in context: NSManagedObjectContext) -> NSManagedObject {
        NSEntityDescription.insertNewObject(forEntityName: DeviceStoreModel.Device.entity, into: context)
    }

    static func deviceRecord(id: String, in context: NSManagedObjectContext) throws -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: DeviceStoreModel.Device.entity)
        request.predicate = NSPredicate(format: "%K == %@", DeviceStoreModel.Device.id, id)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    static func favoriteRecord(deviceID: String, in context: NSManagedObjectContext) throws -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: DeviceStoreModel.Favorite.entity)
        request.predicate = NSPredicate(format: "%K == %@", DeviceStoreModel.Favorite.deviceID, deviceID)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    private static func deleteFavorite(deviceID: String, in context: NSManagedObjectContext) throws {
        if let record = try favoriteRecord(deviceID: deviceID, in: context) {
            context.delete(record)
        }
    }

    static func insert(_ entity: String, in context: NSManagedObjectContext) -> NSManagedObject {
        NSEntityDescription.insertNewObject(forEntityName: entity, into: context)
    }

    private struct Flags {
        let favorites: Set<String>
        let pending: Set<String>
    }

    private static func flags(in context: NSManagedObjectContext) throws -> Flags {
        try Flags(favorites: favoriteIDs(in: context), pending: pendingDeviceIDs(in: context))
    }

    private static func favoriteIDs(in context: NSManagedObjectContext) throws -> Set<String> {
        let request = NSFetchRequest<NSManagedObject>(entityName: DeviceStoreModel.Favorite.entity)
        return try Set(context.fetch(request).compactMap { $0.value(forKey: DeviceStoreModel.Favorite.deviceID) as? String })
    }

    /// Writes server fields only. The favorite flag lives in `FavoriteRecord`, so it can't be clobbered here.
    static func apply(_ device: Device, to record: NSManagedObject) {
        typealias Key = DeviceStoreModel.Device
        record.setValue(device.id, forKey: Key.id)
        record.setValue(device.kind.rawValue, forKey: Key.kind)
        record.setValue(device.name, forKey: Key.name)
        switch device.details {
        case let .video(info):
            record.setValue(info.serial, forKey: Key.serial)
            record.setValue(info.username, forKey: Key.username)
            record.setValue(info.password, forKey: Key.password)
            record.setValue(nil, forKey: Key.macAddress)
        case let .alarm(info):
            record.setValue(info.macAddress, forKey: Key.macAddress)
            record.setValue(info.password, forKey: Key.password)
            record.setValue(nil, forKey: Key.serial)
            record.setValue(nil, forKey: Key.username)
        }
    }

    private static func makeDevice(from record: NSManagedObject, flags: Flags) -> Device? {
        typealias Key = DeviceStoreModel.Device
        func string(_ key: String) -> String {
            record.value(forKey: key) as? String ?? ""
        }
        guard let id = record.value(forKey: Key.id) as? String,
              let kind = DeviceKind(rawValue: string(Key.kind)) else { return nil }
        let details: Device.Details = switch kind {
        case .video: .video(VideoInfo(serial: string(Key.serial), username: string(Key.username), password: string(Key.password)))
        case .alarm: .alarm(AlarmInfo(macAddress: string(Key.macAddress), password: string(Key.password)))
        }
        return Device(
            id: id, name: string(Key.name), details: details,
            isFavorite: flags.favorites.contains(id), isPendingSync: flags.pending.contains(id)
        )
    }
}

/// NotificationCenter tokens are thread-safe to remove from any thread but aren't marked `Sendable`.
private final class ObserverToken: @unchecked Sendable {
    let value: NSObjectProtocol
    init(_ value: NSObjectProtocol) {
        self.value = value
    }
}
