/// What the dashboard shows: loading, the devices, an empty state or an error.
enum DeviceListContent: Equatable {
    case loading
    case devices([Device])
    case empty(DeviceListEmptyReason)
    /// Nothing stored locally and the first sync failed.
    case error(String)
}
