/// Entity and attribute names of `PendingOperationRecord` (offline outbox).
enum PendingOperationRecordKeys {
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
    /// Model version 2.
    static let failedAttempts = "failedAttempts"
    /// Model version 2.
    static let mayHaveBeenApplied = "mayHaveBeenApplied"
}
