import CoreData

/// Core Data model built in code instead of an `.xcdatamodeld`.
///
/// Why: `swift test` on the command line can't compile `.xcdatamodeld` bundles, and a code model is easy to
/// review in a diff. Three entities on purpose:
/// - `DeviceRecord` mirrors the server. Sync can freely insert, update and delete these rows.
/// - `FavoriteRecord` holds only device ids marked as favorite. It is local-only and sync never writes to it,
///   which is how favorites survive every refresh (see README → "Favoritos e sincronização").
/// - `PendingOperationRecord` is the outbox: at most one queued offline change per device.
enum DeviceStoreModel {
    enum Device {
        static let entity = "DeviceRecord"
        static let id = "id"
        static let kind = "kind"
        static let name = "name"
        static let serial = "serial"
        static let username = "username"
        static let password = "password"
        static let macAddress = "macAddress"
    }

    enum Favorite {
        static let entity = "FavoriteRecord"
        static let deviceID = "deviceID"
    }

    enum Operation {
        static let entity = "PendingOperationRecord"
        static let deviceID = "deviceID"
        static let action = "action"
        static let kind = "kind"
        static let name = "name"
        static let serial = "serial"
        static let username = "username"
        static let password = "password"
        static let macAddress = "macAddress"
        static let createdAt = "createdAt"
        static let revision = "revision"
    }

    /// Built once and shared: several containers using different model instances for the same entities confuse Core Data.
    /// It is never mutated after creation, so sharing it across threads is safe.
    nonisolated(unsafe) static let shared: NSManagedObjectModel = makeModel()

    private static func makeModel() -> NSManagedObjectModel {
        let device = NSEntityDescription()
        device.name = Device.entity
        device.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        device.properties = [
            attribute(Device.id),
            attribute(Device.kind),
            attribute(Device.name),
            attribute(Device.serial, optional: true),
            attribute(Device.username, optional: true),
            attribute(Device.password, optional: true),
            attribute(Device.macAddress, optional: true)
        ]
        device.uniquenessConstraints = [[Device.id]]

        let favorite = NSEntityDescription()
        favorite.name = Favorite.entity
        favorite.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        favorite.properties = [attribute(Favorite.deviceID)]
        favorite.uniquenessConstraints = [[Favorite.deviceID]]

        let operation = NSEntityDescription()
        operation.name = Operation.entity
        operation.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        operation.properties = [
            attribute(Operation.deviceID),
            attribute(Operation.action),
            attribute(Operation.kind),
            attribute(Operation.name, optional: true),
            attribute(Operation.serial, optional: true),
            attribute(Operation.username, optional: true),
            attribute(Operation.password, optional: true),
            attribute(Operation.macAddress, optional: true),
            attribute(Operation.createdAt, type: .dateAttributeType),
            attribute(Operation.revision, type: .integer64AttributeType)
        ]
        operation.uniquenessConstraints = [[Operation.deviceID]]

        let model = NSManagedObjectModel()
        model.entities = [device, favorite, operation]
        return model
    }

    private static func attribute(
        _ name: String, type: NSAttributeType = .stringAttributeType, optional: Bool = false
    ) -> NSAttributeDescription {
        let attribute = NSAttributeDescription()
        attribute.name = name
        attribute.attributeType = type
        attribute.isOptional = optional
        return attribute
    }
}
