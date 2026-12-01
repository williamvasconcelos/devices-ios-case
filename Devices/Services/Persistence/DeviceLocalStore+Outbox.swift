import CoreData

/// Outbox: offline changes waiting for the server. One record per device (changes are merged).
extension DeviceLocalStore {
    func enqueue(_ operation: PendingOperation) async throws {
        try await write { context in
            let record = try Self.operationRecord(deviceID: operation.deviceID, in: context)
            let existing = record.flatMap(Self.makeOperation)
            guard let merged = PendingOperation.merge(existing, with: operation) else {
                // Created and deleted offline: nothing ever reaches the server.
                if let record {
                    context.delete(record)
                }
                return
            }
            Self.applyOperation(merged, to: record ?? Self.insert(PendingOperationRecordKeys.entity, in: context))
        }
    }

    func pendingOperations() async throws -> [PendingOperation] {
        try await read { context in
            let request = NSFetchRequest<NSManagedObject>(entityName: PendingOperationRecordKeys.entity)
            request.sortDescriptors = [NSSortDescriptor(key: PendingOperationRecordKeys.createdAt, ascending: true)]
            return try context.fetch(request).compactMap(Self.makeOperation)
        }
    }

    /// The server accepted a queued change. Removes it and stores the server's version of the device (if any),
    /// in one save — unless the user changed the operation meanwhile (different revision): then the newer local
    /// data and the operation stay, and the next sync sends them.
    func completeOperation(deviceID: String, revision: Int, serverDevice: Device?) async throws {
        try await write { context in
            guard let record = try Self.operationRecord(deviceID: deviceID, in: context),
                  Self.makeOperation(record)?.revision == revision else { return }
            context.delete(record)
            if let serverDevice {
                let deviceRecord = try Self.deviceRecord(id: serverDevice.id, in: context) ?? Self.insertDeviceRecord(in: context)
                Self.apply(serverDevice, to: deviceRecord)
            }
        }
    }

    /// Saves the attempt bookkeeping of a change that failed to send (`failedAttempts`, `mayHaveBeenApplied`),
    /// unless the user changed it meanwhile (different revision): new data starts over.
    func recordFailedAttempt(_ operation: PendingOperation) async throws {
        try await write { context in
            guard let record = try Self.operationRecord(deviceID: operation.deviceID, in: context),
                  Self.makeOperation(record)?.revision == operation.revision else { return }
            record.setValue(Int64(operation.failedAttempts), forKey: PendingOperationRecordKeys.failedAttempts)
            record.setValue(operation.mayHaveBeenApplied, forKey: PendingOperationRecordKeys.mayHaveBeenApplied)
        }
    }

    /// Drops an operation the server refused for good.
    func discardOperation(deviceID: String) async throws {
        try await write { context in
            if let record = try Self.operationRecord(deviceID: deviceID, in: context) {
                context.delete(record)
            }
        }
    }

    /// The server created a device that existed only locally: swap the temporary id for the real one, in one save.
    ///
    /// Edge cases while the request was in flight:
    /// - the user edited the device → the merged change is kept as an update of the real id;
    /// - the user deleted the device → a delete of the real id is queued, so the server doesn't keep an orphan.
    func completeCreate(localID: String, created: Device, revision: Int) async throws {
        try await write { context in
            let operation = try Self.operationRecord(deviceID: localID, in: context)
            let localRecord = try Self.deviceRecord(id: localID, in: context)

            guard let operation, let pending = Self.makeOperation(operation) else {
                let delete = PendingOperation(deviceID: created.id, action: .delete(created.kind))
                Self.applyOperation(delete, to: Self.insert(PendingOperationRecordKeys.entity, in: context))
                return
            }

            let deviceRecord = localRecord ?? Self.insertDeviceRecord(in: context)
            if pending.revision == revision {
                context.delete(operation)
                Self.apply(created, to: deviceRecord)
            } else {
                // Keep the newer local data, under the real id, and turn the queued create into an update.
                if localRecord == nil, case let .create(draft) = pending.action {
                    // The local row is missing (e.g. the app died between queueing and saving it): rebuild it
                    // from the queued data so required fields are filled.
                    Self.apply(Device(id: created.id, name: draft.name, details: draft.details), to: deviceRecord)
                } else {
                    deviceRecord.setValue(created.id, forKey: DeviceRecordKeys.id)
                }
                if case let .create(draft) = pending.action {
                    var update = pending
                    update.deviceID = created.id
                    update.action = .update(draft)
                    update.failedAttempts = 0 // the create went through: the update starts fresh
                    update.mayHaveBeenApplied = false
                    Self.applyOperation(update, to: operation)
                }
            }
            if let favorite = try Self.favoriteRecord(deviceID: localID, in: context) {
                favorite.setValue(created.id, forKey: FavoriteRecordKeys.deviceID)
            }
        }
    }

    // MARK: - Mapping

    static func operationRecord(deviceID: String, in context: NSManagedObjectContext) throws -> NSManagedObject? {
        let request = NSFetchRequest<NSManagedObject>(entityName: PendingOperationRecordKeys.entity)
        request.predicate = NSPredicate(format: "%K == %@", PendingOperationRecordKeys.deviceID, deviceID)
        request.fetchLimit = 1
        return try context.fetch(request).first
    }

    static func pendingDeviceIDs(in context: NSManagedObjectContext) throws -> Set<String> {
        let request = NSFetchRequest<NSManagedObject>(entityName: PendingOperationRecordKeys.entity)
        return try Set(context.fetch(request).compactMap { $0.value(forKey: PendingOperationRecordKeys.deviceID) as? String })
    }

    private static func applyOperation(_ operation: PendingOperation, to record: NSManagedObject) {
        typealias Key = PendingOperationRecordKeys
        record.setValue(operation.deviceID, forKey: Key.deviceID)
        record.setValue(operation.createdAt, forKey: Key.createdAt)
        record.setValue(Int64(operation.revision), forKey: Key.revision)
        record.setValue(Int64(operation.failedAttempts), forKey: Key.failedAttempts)
        record.setValue(operation.mayHaveBeenApplied, forKey: Key.mayHaveBeenApplied)
        for key in [Key.name, Key.serial, Key.username, Key.password, Key.macAddress] {
            record.setValue(nil, forKey: key)
        }
        let draft: DeviceDraft?
        switch operation.action {
        case let .create(value):
            record.setValue("create", forKey: Key.action)
            draft = value
        case let .update(value):
            record.setValue("update", forKey: Key.action)
            draft = value
        case let .delete(kind):
            record.setValue("delete", forKey: Key.action)
            record.setValue(kind.rawValue, forKey: Key.kind)
            draft = nil
        }
        guard let draft else { return }
        record.setValue(draft.kind.rawValue, forKey: Key.kind)
        record.setValue(draft.name, forKey: Key.name)
        switch draft.details {
        case let .video(info):
            record.setValue(info.serial, forKey: Key.serial)
            record.setValue(info.username, forKey: Key.username)
            record.setValue(info.password, forKey: Key.password)
        case let .alarm(info):
            record.setValue(info.macAddress, forKey: Key.macAddress)
            record.setValue(info.password, forKey: Key.password)
        }
    }

    private static func makeOperation(_ record: NSManagedObject) -> PendingOperation? {
        typealias Key = PendingOperationRecordKeys
        func string(_ key: String) -> String {
            record.value(forKey: key) as? String ?? ""
        }
        guard let deviceID = record.value(forKey: Key.deviceID) as? String,
              let kind = DeviceKind(rawValue: string(Key.kind)) else { return nil }
        let details: DeviceDetails = switch kind {
        case .video: .video(VideoInfo(serial: string(Key.serial), username: string(Key.username), password: string(Key.password)))
        case .alarm: .alarm(AlarmInfo(macAddress: string(Key.macAddress), password: string(Key.password)))
        }
        let draft = DeviceDraft(name: string(Key.name), details: details)
        let action: PendingOperationAction
        switch string(Key.action) {
        case "create": action = .create(draft)
        case "update": action = .update(draft)
        case "delete": action = .delete(kind)
        default: return nil
        }
        return PendingOperation(
            deviceID: deviceID,
            action: action,
            createdAt: record.value(forKey: Key.createdAt) as? Date ?? .distantPast,
            revision: Int(record.value(forKey: Key.revision) as? Int64 ?? 0),
            failedAttempts: Int(record.value(forKey: Key.failedAttempts) as? Int64 ?? 0),
            mayHaveBeenApplied: record.value(forKey: Key.mayHaveBeenApplied) as? Bool ?? false
        )
    }
}
