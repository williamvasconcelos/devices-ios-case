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
    /// Built once and shared: several containers using different model instances for the same entities confuse Core Data.
    /// It is never mutated after creation, so sharing it across threads is safe.
    nonisolated(unsafe) static let shared: NSManagedObjectModel = makeModel()

    private static func makeModel() -> NSManagedObjectModel {
        let device = NSEntityDescription()
        device.name = DeviceRecordKeys.entity
        device.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        device.properties = [
            attribute(DeviceRecordKeys.id),
            attribute(DeviceRecordKeys.kind),
            attribute(DeviceRecordKeys.name),
            attribute(DeviceRecordKeys.serial, optional: true),
            attribute(DeviceRecordKeys.username, optional: true),
            attribute(DeviceRecordKeys.password, optional: true),
            attribute(DeviceRecordKeys.macAddress, optional: true)
        ]
        device.uniquenessConstraints = [[DeviceRecordKeys.id]]

        let favorite = NSEntityDescription()
        favorite.name = FavoriteRecordKeys.entity
        favorite.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        favorite.properties = [attribute(FavoriteRecordKeys.deviceID)]
        favorite.uniquenessConstraints = [[FavoriteRecordKeys.deviceID]]

        let operation = NSEntityDescription()
        operation.name = PendingOperationRecordKeys.entity
        operation.managedObjectClassName = NSStringFromClass(NSManagedObject.self)
        operation.properties = [
            attribute(PendingOperationRecordKeys.deviceID),
            attribute(PendingOperationRecordKeys.action),
            attribute(PendingOperationRecordKeys.kind),
            attribute(PendingOperationRecordKeys.name, optional: true),
            attribute(PendingOperationRecordKeys.serial, optional: true),
            attribute(PendingOperationRecordKeys.username, optional: true),
            attribute(PendingOperationRecordKeys.password, optional: true),
            attribute(PendingOperationRecordKeys.macAddress, optional: true),
            attribute(PendingOperationRecordKeys.createdAt, type: .dateAttributeType),
            attribute(PendingOperationRecordKeys.revision, type: .integer64AttributeType)
        ]
        operation.uniquenessConstraints = [[PendingOperationRecordKeys.deviceID]]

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
