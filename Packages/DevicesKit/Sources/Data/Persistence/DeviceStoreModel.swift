import CoreData

/// Core Data model built in code instead of an `.xcdatamodeld`.
///
/// Why: `swift test` on the command line can't compile `.xcdatamodeld` bundles, and a code model is easy to
/// review in a diff. Two entities on purpose:
/// - `DeviceRecord` mirrors the server. Sync can freely insert, update and delete these rows.
/// - `FavoriteRecord` holds only device ids marked as favorite. It is local-only and sync never writes to it,
///   which is how favorites survive every refresh (see README → "Favoritos e sincronização").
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

        let model = NSManagedObjectModel()
        model.entities = [device, favorite]
        return model
    }

    private static func attribute(_ name: String, optional: Bool = false) -> NSAttributeDescription {
        let attribute = NSAttributeDescription()
        attribute.name = name
        attribute.attributeType = .stringAttributeType
        attribute.isOptional = optional
        return attribute
    }
}
