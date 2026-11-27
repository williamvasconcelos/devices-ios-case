import Foundation

/// A change made while offline, waiting to be sent to the server (the "outbox").
///
/// There is at most one operation per device: a new change is merged into the existing one, so the server only
/// ever receives the final state (e.g. create + edit becomes one create with the latest data).
public struct PendingOperation: Hashable, Sendable {
    public enum Action: Hashable, Sendable {
        case create(DeviceDraft)
        case update(DeviceDraft)
        case delete(DeviceKind)
    }

    public var deviceID: String
    public var action: Action
    /// Keeps the original position in the queue when operations are merged.
    public var createdAt: Date
    /// Bumped on every merge. Lets the sync tell whether the user changed the operation while it was being sent.
    public var revision: Int

    public init(deviceID: String, action: Action, createdAt: Date = Date(), revision: Int = 0) {
        self.deviceID = deviceID
        self.action = action
        self.createdAt = createdAt
        self.revision = revision
    }

    /// Merges a new change into the one already queued for the same device.
    /// Returns `nil` when they cancel out (a device created and deleted offline never reaches the server).
    public static func merge(_ existing: PendingOperation?, with new: PendingOperation) -> PendingOperation? {
        guard let existing else { return new }
        var merged = existing
        merged.revision = existing.revision + 1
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

/// What a sync of the outbox achieved.
public struct SyncReport: Equatable, Sendable {
    /// Operations accepted by the server.
    public var syncedCount = 0
    /// Names of devices whose change the server refused (e.g. duplicate serial). Those changes were discarded.
    public var rejected: [String] = []
    /// Operations still waiting (the connection dropped again).
    public var remainingCount = 0

    public init(syncedCount: Int = 0, rejected: [String] = [], remainingCount: Int = 0) {
        self.syncedCount = syncedCount
        self.rejected = rejected
        self.remainingCount = remainingCount
    }

    public var isEmpty: Bool {
        syncedCount == 0 && rejected.isEmpty
    }
}

/// Whether a write reached the server or was queued for later.
public enum WriteResult: Equatable, Sendable {
    case synced
    case queued
}

public extension DeviceError {
    /// Errors that say nothing about the operation itself: retry later instead of discarding it.
    var isTransient: Bool {
        switch self {
        case .offline, .timeout, .server, .unauthorized, .missingConfiguration, .invalidResponse, .storage, .unknown: true
        case .conflict, .invalidData, .notFound: false
        }
    }
}

/// Reports connectivity changes. `true` means a network path is available.
public protocol NetworkMonitoring: Sendable {
    func updates() -> AsyncStream<Bool>
}
