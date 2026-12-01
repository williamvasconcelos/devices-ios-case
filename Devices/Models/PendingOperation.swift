import Foundation

/// A change made while offline, waiting to be sent to the server (the "outbox").
///
/// There is at most one operation per device: a new change is merged into the existing one, so the server only
/// ever receives the final state (e.g. create + edit becomes one create with the latest data).
struct PendingOperation: Hashable, Sendable {
    var deviceID: String
    var action: PendingOperationAction
    /// Keeps the original position in the queue when operations are merged.
    var createdAt: Date
    /// Bumped on every merge. Lets the sync tell whether the user changed the operation while it was being sent.
    var revision: Int
    /// Sends the server answered with a failure (5xx, unreadable response). After a few, the change is dropped.
    var failedAttempts: Int
    /// An earlier send got no answer (timeout), so the server may already have applied it. Before sending a create
    /// again, the sync looks for the device on the server, so a slow response never becomes a duplicate.
    var mayHaveBeenApplied: Bool

    init(
        deviceID: String,
        action: PendingOperationAction,
        createdAt: Date = Date(),
        revision: Int = 0,
        failedAttempts: Int = 0,
        mayHaveBeenApplied: Bool = false
    ) {
        self.deviceID = deviceID
        self.action = action
        self.createdAt = createdAt
        self.revision = revision
        self.failedAttempts = failedAttempts
        self.mayHaveBeenApplied = mayHaveBeenApplied
    }

    /// Merges a new change into the one already queued for the same device.
    /// Returns `nil` when they cancel out (a device created and deleted offline never reaches the server).
    ///
    /// New data gets a fresh count of failed attempts. `mayHaveBeenApplied` is kept: an earlier attempt may still
    /// be on the server, whatever the user changed since.
    static func merge(_ existing: PendingOperation?, with new: PendingOperation) -> PendingOperation? {
        guard let existing else { return new }
        var merged = existing
        merged.revision = existing.revision + 1
        merged.failedAttempts = 0
        switch (existing.action, new.action) {
        case let (.create, .update(draft)), let (.create, .create(draft)):
            merged.action = .create(draft)
        case (.create, .delete):
            return nil
        case let (.update, .update(draft)), let (.update, .create(draft)):
            merged.action = .update(draft)
        case let (.update, .delete(kind)), let (.delete, .delete(kind)):
            merged.action = .delete(kind)
        case let (.delete, .create(draft)), let (.delete, .update(draft)):
            // Can't happen through the UI (a deleted device isn't shown); keep the newest intent.
            merged.action = .update(draft)
        }
        return merged
    }
}
