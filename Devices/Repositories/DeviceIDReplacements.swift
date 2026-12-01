import os

/// Temporary ids (`local-…`) that the sync replaced with the server's id during this session.
///
/// A screen opened on a device created offline (Informações, the form, the actions sheet) still holds the
/// temporary id when the device syncs. With this map, the repository keeps following that device under its new id
/// instead of reporting it as removed.
final class DeviceIDReplacements: Sendable {
    private let replacements = OSAllocatedUnfairLock<[String: String]>(initialState: [:])

    func record(_ temporaryID: String, replacedBy serverID: String) {
        replacements.withLock { $0[temporaryID] = serverID }
    }

    /// Undoes `record` when the swap couldn't be saved: the device still has its temporary id.
    func forget(_ temporaryID: String) {
        replacements.withLock { $0[temporaryID] = nil }
    }

    /// The id the device has now: the server's id if `id` was replaced, otherwise `id` itself.
    func currentID(for id: String) -> String {
        replacements.withLock { $0[id] } ?? id
    }
}
