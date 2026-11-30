/// Whether a write reached the server or was queued for later.
enum WriteResult: Equatable, Sendable {
    case synced
    case queued
}
