/// What a queued offline change does on the server.
enum PendingOperationAction: Hashable, Sendable {
    case create(DeviceDraft)
    case update(DeviceDraft)
    case delete(DeviceKind)
}
