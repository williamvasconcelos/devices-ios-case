/// Where the Core Data store lives.
enum DeviceStoreType: Sendable {
    /// SQLite file in Application Support. Survives app restarts.
    case persistent
    /// SQLite at /dev/null: same behavior as the real store (constraints included), nothing on disk. For tests.
    case inMemory
}
